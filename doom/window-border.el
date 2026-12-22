;;; $DOOMDIR/window-border.el -*- lexical-binding: t; -*-

;; A coloured border around the window you're in. Loaded from config.el.
;;
;; Emacs draws window dividers in one colour for the whole frame, so it can't
;; colour only the active window's dividers. The border is built from parts
;; that belong to each window instead (the same idea as the
;; selected-window-accent-mode package):
;;
;;   - sides:  the window's fringes
;;   - top:    a strip across the top of the window (its tab line)
;;   - bottom: a frame drawn around the window's modeline, or in a window
;;             with no modeline (Claude, terminals, some popups) a strip
;;             like the top one
;;
;; Every window has these parts at the same size, so nothing moves when you
;; switch; only the active window's are coloured. The colour is Catppuccin's
;; Lavender, which its style guide names as the "active border" colour.
;;
;; The strips make each window a few pixels shorter. claude-code-ide never
;; resizes a Claude terminal's height on its own (see config.el), so a
;; terminal can end up taller than its window (its last line cut off) or
;; shorter (an empty band at the bottom). `my/border--fit-claude' fits such
;; terminals to their window; it only acts when the row count is off.
;;
;; While the minibuffer is open (M-x, SPC f f, ...), the window you came from
;; keeps the border. M-x my/window-border-mode switches it off and on.

(defvar my/border-color "#7287fd"
  "Border colour: Catppuccin Latte Lavender.")

(defvar my/border-width 3
  "Thickness of the border on every side, in pixels.
The sides are the fringes, so this is also the fringe width; Doom's git
gutter draws its bars at half of it.")

(defface my/border-side
  `((t :background ,my/border-color :foreground "#eff1f5"))
  "Fringes of the active window. The light foreground keeps fringe arrows
visible on the coloured background.")

(defface my/border-top
  `((t :background ,my/border-color))
  "Top strip of the active window.")

;; How it works: each buffer's `face-remapping-alist' gets entries like
;;   (fringe (:filtered (:window my/border-active t) my/border-side) ...)
;; which apply only in windows whose `my/border-active' parameter is t, so the
;; same buffer shown in two windows is coloured in one only.

(defvar-local my/border--cookies nil
  "This buffer's remap cookies, for `face-remap-remove-relative'.")
;; Keep them through a major-mode change, which wipes the remaps, so
;; `my/border--reinstall-h' knows to put them back.
(put 'my/border--cookies 'permanent-local t)

(defvar my/border--bottom-strip
  (propertize " " 'display `(space :align-to right :height (,my/border-width)))
  "Modeline that draws the bottom strip in windows with no modeline.")

(defun my/border--no-mode-line-p ()
  "Non-nil if this buffer shows no modeline of its own."
  (or (null mode-line-format) (eq mode-line-format my/border--bottom-strip)))

(defun my/border--install ()
  "Add the active-window remaps in front of this buffer's other remaps.
They must come before solaire's remaps of the same faces, so this runs again
whenever `solaire-mode' redoes its remaps."
  (mapc #'face-remap-remove-relative my/border--cookies)
  (setq my/border--cookies
        (list (face-remap-add-relative
               'fringe '(:filtered (:window my/border-active t) my/border-side))
              (face-remap-add-relative
               'tab-line '(:filtered (:window my/border-active t) my/border-top))))
  ;; No modeline: turn the modeline faces into the bottom strip, Lavender in
  ;; the active window and the window's background elsewhere.
  (when (my/border--no-mode-line-p)
    (let ((bg (face-background (if (bound-and-true-p solaire-mode)
                                   'solaire-default-face
                                 'default)
                               nil t)))
      (push (face-remap-add-relative
             'mode-line-active
             `(:box nil :height 0.1 :background ,my/border-color))
            my/border--cookies)
      (push (face-remap-add-relative
             'mode-line-inactive `(:box nil :height 0.1 :background ,bg))
            my/border--cookies))))

(defun my/border--reinstall-h ()
  (when my/border--cookies
    (my/border--install)))

(defun my/border--active-window (frame)
  "The window in FRAME you are working in. The minibuffer doesn't count."
  (let ((win (frame-selected-window frame)))
    (if (window-minibuffer-p win)
        (or (and (eq frame (selected-frame)) (minibuffer-selected-window))
            (get-mru-window frame nil t))
      win)))

(defun my/border--update (&rest _)
  "Colour the border of the active window in every frame, and only that one."
  (dolist (frame (frame-list))
    (let ((active (my/border--active-window frame)))
      (dolist (win (window-list frame 'no-minibuf))
        (with-current-buffer (window-buffer win)
          (unless my/border--cookies
            (my/border--install)))
        ;; Windows with no modeline get the bottom strip in its place.
        (let ((strip (and my/window-border-mode
                          (with-current-buffer (window-buffer win)
                            (my/border--no-mode-line-p))
                          my/border--bottom-strip)))
          (unless (eq strip (window-parameter win 'mode-line-format))
            (set-window-parameter win 'mode-line-format strip)))
        (let ((on (and my/window-border-mode (eq win active))))
          (unless (eq on (window-parameter win 'my/border-active))
            (set-window-parameter win 'my/border-active on)
            (force-window-update win)
            (my/border--repaint-fringes win)))))))

(defun my/border--repaint-fringes (win)
  "Make Emacs repaint WIN's fringes in their new colour.
Emacs doesn't redraw fringes when only their face changes, so the old
colour would stay. Changing the window's margins makes it repaint the whole
window, fringes included: widen the left margin by a column and put it
straight back. Both happen before the next redisplay, so the window never
changes size. (Margins, not fringes, because `window-margins' gives back
exactly what was set, \"not set\" included, so nothing is left pinned.)"
  (pcase-let ((`(,left . ,right) (window-margins win)))
    (set-window-margins win (1+ (or left 0)) right)
    (set-window-margins win left right)))

(defun my/border--fit-claude (&rest _)
  "Fit each Claude terminal whose row count doesn't match its window."
  (dolist (frame (frame-list))
    (dolist (win (window-list frame 'no-minibuf))
      (with-current-buffer (window-buffer win)
        (when (and (bound-and-true-p claude-code-ide--session)
                   (eq major-mode 'ghostel-mode)
                   (bound-and-true-p ghostel--term-rows)
                   (/= ghostel--term-rows (window-body-height win)))
          ;; Pretend the terminal was never sized, so claude-code-ide lets
          ;; the height change through this one time.
          (let ((claude-code-ide--ghostel-sized nil))
            (ghostel--adjust-size win t)))))))

(defun my/border--fit-claude-soon (&rest _)
  "Run `my/border--fit-claude' once redisplay is done."
  (run-at-time 0 nil #'my/border--fit-claude))

(defvar my/border--top-strip
  (propertize " " 'display `(space :align-to right :height (,my/border-width)))
  "`tab-line-format' that draws the top strip: one stretch of space.")

(define-minor-mode my/window-border-mode
  "Draw a coloured border around the window you're in."
  :global t
  (if my/window-border-mode
      (progn
        (setq-default tab-line-format my/border--top-strip)
        (add-hook 'window-selection-change-functions #'my/border--update)
        (add-hook 'window-buffer-change-functions #'my/border--update)
        (add-hook 'after-change-major-mode-hook #'my/border--reinstall-h)
        (add-hook 'solaire-mode-hook #'my/border--reinstall-h)
        (add-hook 'window-size-change-functions #'my/border--fit-claude-soon)
        (add-hook 'window-buffer-change-functions #'my/border--fit-claude-soon)
        (add-hook 'window-selection-change-functions #'my/border--fit-claude-soon)
        (my/border--update)
        (my/border--fit-claude-soon))
    (when (equal (default-value 'tab-line-format) my/border--top-strip)
      (setq-default tab-line-format nil))
    (remove-hook 'window-selection-change-functions #'my/border--update)
    (remove-hook 'window-buffer-change-functions #'my/border--update)
    (remove-hook 'after-change-major-mode-hook #'my/border--reinstall-h)
    (remove-hook 'solaire-mode-hook #'my/border--reinstall-h)
    (remove-hook 'window-size-change-functions #'my/border--fit-claude-soon)
    (remove-hook 'window-buffer-change-functions #'my/border--fit-claude-soon)
    (remove-hook 'window-selection-change-functions #'my/border--fit-claude-soon)
    (my/border--update)                 ; uncolours every window
    (dolist (buf (buffer-list))
      (with-current-buffer buf
        (mapc #'face-remap-remove-relative my/border--cookies)
        (setq my/border--cookies nil)))))

;; The top strip is the tab line, which nothing else in this config uses. Tiny
;; font, so the strip's own height sets the line's height. It takes the
;; window's background, except in the active window (see the remaps above).
;; The modeline frame: Lavender on the active modeline; on inactive ones the
;; same width in their own background colour, so every modeline is the same
;; height.
(custom-set-faces!
  '(tab-line :inherit default :height 0.1 :box nil :underline nil :overline nil)
  `(mode-line-active
    :box (:line-width ,my/border-width :color ,my/border-color))
  `(mode-line-inactive
    :box (:line-width ,my/border-width :color "#dce0e8"))
  `(solaire-mode-line-inactive-face
    :box (:line-width ,my/border-width :color "#dce0e8")))

(add-hook 'doom-init-ui-hook #'my/window-border-mode)
;; The sides of the border are the fringes. Doom's git-gutter module sets them
;; to 8 pixels before this file loads; make them the side width instead.
(when (fboundp 'fringe-mode)
  (fringe-mode my/border-width))

;; When this file is evaluated in a running Emacs, start straight away.
(when doom-init-time
  (my/window-border-mode 1))
