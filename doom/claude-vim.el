;;; $DOOMDIR/claude-vim.el -*- lexical-binding: t; -*-

;; Vim editing in Claude Code's prompt box (loaded from config.el).
;;
;; Claude runs as a full-screen app in a ghostel terminal. There evil-ghostel
;; leaves every key to plain Evil, which can't change terminal text: `ciw',
;; `dw', `x', `p' and the rest do nothing, and `i' / `a' type at Claude's own
;; cursor instead of ours. Here, inside Claude's prompt box, those commands
;; send Claude the keys that make the same edit: arrow keys to move its
;; cursor, backspace to delete, bracketed paste to type, Ctrl+J for a newline
;; and Ctrl+_ to undo. Outside the box, and in other full-screen apps (htop,
;; vim), every command behaves as before.
;;
;; Positions in the box are counted as Claude counts them: one step for each
;; character it moves over with an arrow key, from the start of the prompt.
;; That number stays right when Claude rewraps lines or moves the box, which
;; buffer positions don't.
;;
;; The box looks like this (each line starts with 2 columns: "❯ " or "  "):
;;
;;   ────────────────────────────────
;;   ❯ first line of the prompt
;;     its next line
;;   ────────────────────────────────

(require 'cl-lib)

;;; Finding the box

(defun my/claude-prompt-bounds ()
  "Return (BEG . END) of Claude's prompt box around the terminal cursor, or nil.
BEG is the start of its first line, END the start of the border below it."
  (when ghostel--cursor-char-pos
    (save-excursion
      (goto-char ghostel--cursor-char-pos)
      (let ((end (save-excursion
                   (and (re-search-forward "^───" nil t) (line-beginning-position))))
            (beg (and (re-search-backward "^───" nil t)
                      (line-beginning-position 2))))
        (and beg end
             (progn (goto-char beg) (looking-at-p "[❯!]"))
             (cons beg end))))))

(defun my/claude-box (&optional pos)
  "Return Claude's prompt box when POS (default point) is inside it, else nil."
  (when-let* (((derived-mode-p 'ghostel-mode))
              ((bound-and-true-p evil-ghostel-mode))
              ((evil-ghostel--terminal-live-p))
              ((ghostel-alt-screen-p))
              (box (my/claude-prompt-bounds))
              (pos (or pos (point)))
              ((<= (car box) pos))
              ((< pos (cdr box))))
    box))

;;; Reading one line of the box

(defun my/claude--greyed-p (pos)
  "Non-nil when the text at POS is a greyed-out suggestion, not typed text."
  (when-let* ((color (evil-ghostel--fg-color pos)))
    (evil-ghostel--greyed-out-p color)))

(defun my/claude--text-beg (&optional pos)
  "Return where the text of POS's line starts, after its 2-column prefix."
  (save-excursion
    (when pos (goto-char pos))
    (min (+ (line-beginning-position) 2) (line-end-position))))

(defun my/claude--text-end (&optional pos)
  "Return where the typed text of POS's line ends, before any suggestion.
Trailing blanks don't count, except up to Claude's cursor: the screen
can keep a stale blank cell where Claude's cursor was drawn."
  (save-excursion
    (when pos (goto-char pos))
    (let* ((beg (my/claude--text-beg))
           (cursor (and ghostel--cursor-char-pos
                        (<= beg ghostel--cursor-char-pos (line-end-position))
                        ghostel--cursor-char-pos))
           (end (line-end-position)))
      (while (and (> end beg) (my/claude--greyed-p (1- end)))
        (setq end (1- end)))
      (while (and (> end (max beg (or cursor 0)))
                  (memq (char-before end) '(?\s ?\t)))
        (setq end (1- end)))
      end)))

(defun my/claude--next-line (box)
  "Return the start of the box line after point's, or nil on the last one."
  (let ((next (line-beginning-position 2)))
    (and (< next (cdr box)) next)))

(defun my/claude--max-width ()
  "Return the widest a box line can be, its prefix included."
  (- ghostel--term-cols 2))

(defun my/claude--mid-word-wrap-p ()
  "Non-nil when point's line was cut inside a word too long for the box.
Then no character is hidden at the line break. Claude hides the space it
wraps at, and a typed newline is a character too."
  (let ((bol (line-beginning-position))
        (eol (line-end-position)))
    (and (>= (string-width (buffer-substring bol eol)) (my/claude--max-width))
         (not (memq (char-before eol) '(?\s ?\t)))
         (save-excursion
           (forward-line 1)
           (let ((beg (my/claude--text-beg)))
             (and (< beg (line-end-position))
                  (not (memq (char-after beg) '(?\s ?\t)))))))))

(defun my/claude--typed-newline-p ()
  "Guess whether point's line ends in a typed newline rather than a wrap.
It must be one when the next line's first word would have fitted here."
  (let ((width (string-width (buffer-substring (line-beginning-position)
                                               (my/claude--text-end))))
        (word (save-excursion
                (forward-line 1)
                (goto-char (my/claude--text-beg))
                (buffer-substring (point)
                                  (progn (skip-chars-forward "^ \t\n") (point))))))
    (<= (+ width 1 (string-width word)) (my/claude--max-width))))

;;; Counting Claude's cursor steps

(defconst my/claude--chip-re "\\[\\(?:Pasted text\\|Image\\) #[0-9]+[^]\n]*\\]"
  "A pasted-text or image chip, which Claude's cursor moves over in one step.")

(defun my/claude--steps (beg end)
  "Count Claude's cursor steps from BEG to END, both on one line.
Claude steps over a whole character cluster, so a combining mark (Thai
vowels and tone marks) adds none. Greyed-out suggestions add none either."
  (let ((n 0))
    (save-excursion
      (goto-char beg)
      (while (< (point) end)
        (if (looking-at my/claude--chip-re)
            (progn (setq n (1+ n))
                   (goto-char (match-end 0)))
          (unless (or (zerop (char-width (char-after)))
                      (my/claude--greyed-p (point)))
            (setq n (1+ n)))
          (forward-char 1))))
    n))

(defun my/claude--string-steps (text)
  "Count Claude's cursor steps over TEXT once typed (a newline is one)."
  (cl-count-if (lambda (c) (or (eq c ?\n) (> (char-width c) 0))) text))

(defun my/claude--line-steps ()
  "Count the steps over point's line and the line break after it."
  (+ (my/claude--steps (my/claude--text-beg) (my/claude--text-end))
     (if (my/claude--mid-word-wrap-p) 0 1)))

(defun my/claude--offset (box pos)
  "Return POS in BOX as Claude's cursor steps from the start of the prompt."
  (save-excursion
    (goto-char (car box))
    (let ((n 0))
      (while (and (< (line-end-position) pos) (my/claude--next-line box))
        (setq n (+ n (my/claude--line-steps)))
        (forward-line 1))
      (let ((beg (my/claude--text-beg)))
        (+ n (my/claude--steps beg (max beg (min pos (my/claude--text-end)))))))))

(defun my/claude--pos (box offset)
  "Return the position in BOX that is OFFSET steps from the start of the prompt."
  (save-excursion
    (goto-char (car box))
    (let ((left offset))
      ;; An offset equal to a line's length is its end, not the next line.
      (while (and (my/claude--next-line box)
                  (> left (my/claude--steps (my/claude--text-beg)
                                            (my/claude--text-end))))
        (setq left (- left (my/claude--line-steps)))
        (forward-line 1))
      (goto-char (my/claude--text-beg))
      (let ((end (my/claude--text-end)))
        (while (and (> left 0) (< (point) end))
          (let ((next (if (looking-at my/claude--chip-re)
                          (match-end 0)
                        (1+ (point)))))
            (setq left (- left (my/claude--steps (point) next)))
            (goto-char next)))
        ;; Step past combining marks, which belong to the character before.
        (while (and (< (point) end) (zerop (char-width (char-after))))
          (forward-char 1))
        (point)))))

(defun my/claude--cursor-offset ()
  "Return Claude's own cursor as steps from the start of the prompt, or nil."
  (when-let* ((box (my/claude-prompt-bounds))
              (cursor ghostel--cursor-char-pos))
    (my/claude--offset box cursor)))

(defun my/claude--end-offset ()
  "Return the offset of the end of the typed text, or nil."
  (when-let* ((box (my/claude-prompt-bounds)))
    (my/claude--offset box (my/claude--text-end (1- (cdr box))))))

;;; Moving Claude's cursor and changing text

(defun my/claude--wait-for (offset)
  "Wait (at most ~1s) for Claude to redraw with its cursor at OFFSET."
  (let ((deadline (+ (float-time) 1.0)))
    (evil-ghostel--sync-render)
    (while (and (not (eql (my/claude--cursor-offset) offset))
                (< (float-time) deadline))
      (accept-process-output ghostel--process 0.02)
      (evil-ghostel--sync-render))))

(defun my/claude--goto-offset (offset)
  "Move Claude's cursor to OFFSET with arrow keys, and point with it.
Never goes past the typed text, where a right arrow would accept a
suggestion. Return non-nil when the cursor got there."
  (let* ((end (my/claude--end-offset))
         (target (and end (min offset end)))
         (tries 0) cur)
    ;; Claude may land elsewhere than counted (a chip, an unusual
    ;; character), so look again after each move.
    (while (and target (< tries 3)
                (setq cur (my/claude--cursor-offset))
                (/= cur target))
      (setq tries (1+ tries))
      (dotimes (_ (abs (- target cur)))
        (ghostel--send-encoded (if (< cur target) "right" "left") ""))
      (my/claude--wait-for target))
    (evil-ghostel--reset-cursor-point)
    (and target (eql (my/claude--cursor-offset) target))))

(defun my/claude-goto (pos)
  "Move Claude's cursor to POS, kept within the text of its line.
Signal an error when it doesn't get there."
  (let ((box (my/claude-prompt-bounds)))
    (or (and box (my/claude--goto-offset (my/claude--offset box pos)))
        (user-error "Couldn't move Claude's cursor there"))))

(defun my/claude--delete-offsets (beg end)
  "Delete the text between offsets BEG and END; return how many steps."
  (let ((n (- end beg)))
    (when (> n 0)
      (unless (my/claude--goto-offset end)
        (user-error "Couldn't move Claude's cursor there; nothing deleted"))
      (dotimes (_ n)
        (ghostel--send-encoded "backspace" ""))
      (my/claude--wait-for beg)
      (evil-ghostel--reset-cursor-point))
    (max n 0)))

(defun my/claude-delete-region (beg end)
  "Delete BEG..END of the prompt; return how many steps were deleted."
  (let ((box (my/claude-prompt-bounds)))
    (my/claude--delete-offsets (my/claude--offset box beg)
                               (my/claude--offset box end))))

(defvar my/claude--raw-paste nil
  "The real `ghostel--paste-text' while `my/claude--with-helpers' replaces it.")

(defun my/claude-type (text)
  "Type TEXT at Claude's cursor. A newline becomes Ctrl+J.
Pasting several lines at once would turn them into a [Pasted text] chip."
  (let ((start (my/claude--cursor-offset))
        (first t))
    (dolist (line (split-string (substring-no-properties text) "\n"))
      (unless first (ghostel--send-encoded "j" "ctrl"))
      (setq first nil)
      (unless (string-empty-p line)
        (funcall (or my/claude--raw-paste #'ghostel--paste-text) line)))
    ;; Wait for the redraw, so the next command sees the new text.
    (if start
        (my/claude--wait-for (+ start (my/claude--string-steps text)))
      (evil-ghostel--sync-render)))
  (evil-ghostel--reset-cursor-point))

(defun my/claude-clamp (beg end)
  "Limit BEG..END to the typed text of the prompt; return (BEG . END).
A position in a line's prefix moves to its text. A whole-line range on
the last line takes the line break before it, as `dd' should."
  (let* ((box (my/claude-prompt-bounds))
         (beg (or beg (point)))
         (end (or end beg))
         (fix (lambda (pos)
                (let ((pos (min (max pos (car box)) (1- (cdr box)))))
                  (min (max pos (my/claude--text-beg pos))
                       (my/claude--text-end pos)))))
         (b (funcall fix beg))
         (e (funcall fix end)))
    (when (and (>= end (cdr box))
               (> beg (car box))
               (= beg (save-excursion (goto-char beg) (line-beginning-position))))
      (setq b (my/claude--text-end (1- beg))))
    (cons b (max b e))))

(defun my/claude-box-text (beg end)
  "Return the prompt text from BEG to END, without line prefixes."
  (let ((box (my/claude-prompt-bounds))
        (parts nil))
    (save-excursion
      (goto-char beg)
      (while (and (< (point) end) (< (point) (cdr box)))
        (let ((s (max beg (my/claude--text-beg)))
              (e (min end (my/claude--text-end))))
          (when (< s e)
            (push (buffer-substring-no-properties s e) parts))
          (when (> end (line-end-position))
            (push (cond ((not (my/claude--next-line box)) "\n")
                        ((my/claude--mid-word-wrap-p) "")
                        ((my/claude--typed-newline-p) "\n")
                        (t " "))
                  parts)))
        (forward-line 1)))
    (apply #'concat (nreverse parts))))

(defun my/claude--segments (beg end)
  "Return the offset ranges of the text from BEG to END, one per line.
The last line comes first: changing it leaves the offsets above it right."
  (let* ((box (my/claude-prompt-bounds))
         (range (my/claude-clamp beg end))
         (beg (car range))
         (end (cdr range))
         (segments nil))
    (save-excursion
      (goto-char beg)
      (while (and (<= (point) end) (< (point) (cdr box)))
        (let ((s (max beg (my/claude--text-beg)))
              (e (min end (my/claude--text-end))))
          (when (< s e)
            (push (cons (my/claude--offset box s) (my/claude--offset box e))
                  segments)))
        (forward-line 1)))
    segments))

;;; Lines as Claude sees them (a wrapped line is one line)

(defun my/claude--line-start (pos)
  "Return the start of the text of the prompt line holding POS."
  (let ((box (my/claude-prompt-bounds)))
    (save-excursion
      (goto-char pos)
      (while (and (> (line-beginning-position) (car box))
                  (save-excursion (forward-line -1)
                                  (not (my/claude--typed-newline-p))))
        (forward-line -1))
      (my/claude--text-beg))))

(defun my/claude--line-end (pos)
  "Return the end of the text of the prompt line holding POS."
  (let ((box (my/claude-prompt-bounds)))
    (save-excursion
      (goto-char pos)
      (while (and (my/claude--next-line box)
                  (not (my/claude--typed-newline-p)))
        (forward-line 1))
      (my/claude--text-end))))

(defun my/claude--point-in-text ()
  "Return point, moved into the text of its line."
  (min (max (point) (my/claude--text-beg)) (my/claude--text-end)))

;;; Commands

(defun my/claude-insert ()
  "Enter insert state at point (i)."
  (interactive)
  (my/claude-goto (my/claude--point-in-text))
  (evil-insert-state 1))

(defun my/claude-append ()
  "Enter insert state after the character at point (a)."
  (interactive)
  (let ((pos (my/claude--point-in-text)))
    (my/claude-goto (min (1+ pos) (my/claude--text-end))))
  (evil-insert-state 1))

(defun my/claude-insert-line ()
  "Enter insert state at the line's first non-blank character (I)."
  (interactive)
  (let ((pos (my/claude--line-start (point))))
    (my/claude-goto (save-excursion (goto-char pos)
                                    (skip-chars-forward " \t" (line-end-position))
                                    (point))))
  (evil-insert-state 1))

(defun my/claude-append-line ()
  "Enter insert state at the end of the line (A)."
  (interactive)
  (my/claude-goto (my/claude--line-end (point)))
  (evil-insert-state 1))

(defun my/claude-open-below ()
  "Open a new line below this one and enter insert state (o)."
  (interactive)
  (my/claude-goto (my/claude--line-end (point)))
  (my/claude-type "\n")
  (evil-insert-state 1))

(defun my/claude-open-above ()
  "Open a new line above this one and enter insert state (O)."
  (interactive)
  (my/claude-goto (my/claude--line-start (point)))
  (let ((start (my/claude--cursor-offset)))
    (my/claude-type "\n")
    (my/claude--goto-offset start))
  (evil-insert-state 1))

(defun my/claude-paste (count register before)
  "Paste REGISTER COUNT times, BEFORE point or after it (p and P).
Whole lines go on a line of their own, below or above this one."
  (when-let* ((text (if register (evil-get-register register) (current-kill 0))))
    (let* ((text (substring-no-properties text))
           (n (prefix-numeric-value count))
           (linewise (string-suffix-p "\n" text))
           (body (if linewise (substring text 0 -1) text)))
      (cond
       ((and linewise before)
        (my/claude-goto (my/claude--line-start (point)))
        (dotimes (_ n) (my/claude-type (concat body "\n"))))
       (linewise
        (my/claude-goto (my/claude--line-end (point)))
        (dotimes (_ n) (my/claude-type (concat "\n" body))))
       (t
        (let ((pos (my/claude--point-in-text)))
          (my/claude-goto (if before pos (min (1+ pos) (my/claude--text-end))))
          (dotimes (_ n) (my/claude-type body))))))))

(defun my/claude-undo (count)
  "Undo COUNT edits with Claude's own undo (Ctrl+_)."
  (dotimes (_ (or count 1))
    (ghostel--send-encoded "_" "ctrl"))
  (evil-ghostel--sync-render)
  (evil-ghostel--reset-cursor-point))

(defun my/claude-transform (beg end fn)
  "Replace each line's text from BEG to END with FN applied to it.
Line breaks are left alone, so wrapped lines stay wrapped."
  (let ((box (my/claude-prompt-bounds)))
    (dolist (seg (my/claude--segments beg end))
      (let* ((s (my/claude--pos box (car seg)))
             (e (my/claude--pos box (cdr seg)))
             (old (buffer-substring-no-properties s e))
             (new (funcall fn old)))
        (unless (equal old new)
          (my/claude--delete-offsets (car seg) (cdr seg))
          (my/claude-type new)
          (setq box (my/claude-prompt-bounds)))))))

(defun my/claude--invert-case (text)
  "Return TEXT with upper and lower case swapped."
  (apply #'string (mapcar (lambda (c) (if (eq c (upcase c)) (downcase c) (upcase c)))
                          text)))

(defun my/claude-join (beg end)
  "Join the lines from BEG to END with one space between them (J)."
  (let* ((box (my/claude-prompt-bounds))
         (lines (max 1 (1- (count-lines beg end))))
         (joins nil))
    ;; Each join replaces a line's end, its line break and the next line's
    ;; leading blanks with a space. Start with the last, as for transform.
    (save-excursion
      (goto-char beg)
      (dotimes (_ lines)
        (when (my/claude--next-line box)
          (let* ((s (my/claude--text-end))
                 (e (save-excursion (forward-line 1)
                                    (goto-char (my/claude--text-beg))
                                    (skip-chars-forward " \t" (line-end-position))
                                    (point)))
                 (space (and (> s (my/claude--text-beg))
                             (not (memq (char-before s) '(?\s ?\t)))
                             (save-excursion (goto-char e) (not (eolp))))))
            (push (list (my/claude--offset box s) (my/claude--offset box e) space)
                  joins))
          (forward-line 1))))
    (pcase-dolist (`(,s ,e ,space) joins)
      (my/claude--delete-offsets s e)
      (when space (my/claude-type " ")))))

;;; Hooking it in

(defun my/claude--with-box (orig args fn &optional at-point)
  "Run FN with ARGS when they point into Claude's prompt box, else ORIG.
The box is checked at the first argument (an operator's range start)
when it is a position, but at point if AT-POINT is non-nil (a command
whose first argument is a count)."
  (if (my/claude-box (and (not at-point) (integer-or-marker-p (car args))
                          (car args)))
      (apply fn args)
    (apply orig args)))

(defun my/claude--with-helpers (orig &rest args)
  "Run evil-ghostel command ORIG with ARGS, its helpers aimed at Claude's box.
evil-ghostel's shell-prompt operators then work in the box as well: they
find the editable text and change it through these functions."
  (my/claude--with-box
   orig args
   (lambda (&rest args)
     (cl-letf* ((raw-paste (symbol-function 'ghostel--paste-text))
                ((symbol-function 'evil-ghostel--prompt-active-p) #'always)
                ((symbol-function 'evil-ghostel--clamp) #'my/claude-clamp)
                ((symbol-function 'evil-ghostel-goto-input-position) #'my/claude-goto)
                ((symbol-function 'evil-ghostel-delete-input-region)
                 #'my/claude-delete-region)
                ((symbol-function 'ghostel--paste-text)
                 (lambda (text)
                   (let ((my/claude--raw-paste raw-paste))
                     (my/claude-type text))))
                ((symbol-function 'evil-ghostel-insert) #'my/claude-insert))
       (apply orig args)))))

(defun my/claude-change-a (orig beg end &optional type &rest args)
  "Keep the line itself when `cc' or `S' changes a whole line in the box."
  (when (and (eq type 'line) (my/claude-box beg))
    (setq end (my/claude--text-end (max beg (1- end)))))
  (apply orig beg end type args))

(defun my/claude--to-line-end (orig beg end type args operator)
  "Run `D' or `C' as OPERATOR from BEG to the end of a wrapped line.
Without this they stop where the line wraps. Outside the box, in visual
state or for whole lines, run ORIG with BEG, END, TYPE and ARGS."
  (let ((start (or beg (point))))       ; `D' and `C' come without a range
    (if (and (my/claude-box start)
             (not (evil-visual-state-p))
             (not (memq type '(line screen-line block))))
        (apply operator start (my/claude--line-end start) type args)
      (apply orig beg end type args))))

(defun my/claude-delete-line-a (orig beg end &optional type &rest args)
  "Make `D' in the box delete to the end of a wrapped line."
  (my/claude--to-line-end orig beg end type args #'evil-ghostel-delete))

(defun my/claude-change-line-a (orig beg end &optional type &rest args)
  "Make `C' in the box change to the end of a wrapped line."
  (my/claude--to-line-end orig beg end type args #'evil-ghostel-change))

(defun my/claude-filter-text-a (orig beg end &optional delete)
  "Copy text from Claude's prompt box without the line prefixes."
  (let ((b (min beg end))
        (e (max beg end))
        box)
    (if (and (not delete)
             (setq box (my/claude-box b))
             (<= e (cdr box)))
        (my/claude-box-text b e)
      (funcall orig beg end delete))))

(defun my/claude-apply-on-block-a (orig func beg end pass-columns &rest args)
  "Change a block in Claude's box one line at a time, the last line first.
Each change redraws the box, so the lines are found again by offset."
  (if (or pass-columns (not (my/claude-box beg)))
      (apply orig func beg end pass-columns args)
    (let (ranges)
      (apply orig (lambda (b e &rest _)
                    (let ((box (my/claude-prompt-bounds)))
                      (push (cons (my/claude--offset box b) (my/claude--offset box e))
                            ranges)))
             beg end nil args)
      (dolist (range ranges)
        (let ((box (my/claude-prompt-bounds)))
          (apply func (my/claude--pos box (car range)) (my/claude--pos box (cdr range))
                 args))))))

(defmacro my/claude--route (command fn &optional at-point)
  "Make COMMAND run FN, with the same arguments, inside Claude's box.
AT-POINT is passed to `my/claude--with-box'."
  `(advice-add ',command :around
    (lambda (orig &rest args)
      (my/claude--with-box orig args ,fn ,at-point))
    '((name . ,(intern (format "my/claude-%s" command))))))

(defun my/claude-cursor-to-point-h ()
  "Move Claude's cursor to point on entering insert state in its box.
A safety net for ways into insert state other than the commands above."
  (when (my/claude-box)
    (condition-case err
        (my/claude-goto (my/claude--point-in-text))
      (user-error (message "%s" (error-message-string err))))))

(after! evil-ghostel
  ;; evil-ghostel's operators, aimed at the box.
  (dolist (command '(evil-ghostel-delete evil-ghostel-delete-line
                     evil-ghostel-delete-char evil-ghostel-delete-backward-char
                     evil-ghostel-change evil-ghostel-change-line
                     evil-ghostel-substitute evil-ghostel-substitute-line
                     evil-ghostel-replace))
    (advice-add command :around #'my/claude--with-helpers))
  (advice-add 'evil-ghostel-change :around #'my/claude-change-a)
  (advice-add 'evil-ghostel-delete-line :around #'my/claude-delete-line-a)
  (advice-add 'evil-ghostel-change-line :around #'my/claude-change-line-a)
  ;; Commands with their own version for the box.
  (my/claude--route evil-ghostel-insert (lambda () (my/claude-insert)))
  (my/claude--route evil-ghostel-append (lambda () (my/claude-append)))
  (my/claude--route evil-ghostel-insert-line (lambda () (my/claude-insert-line)))
  (my/claude--route evil-ghostel-append-line (lambda () (my/claude-append-line)))
  (my/claude--route evil-ghostel-paste-after
                    (lambda (&optional count register _)
                      (my/claude-paste count (or register evil-this-register) nil))
                    t)
  (my/claude--route evil-ghostel-paste-before
                    (lambda (&optional count register _)
                      (my/claude-paste count (or register evil-this-register) t))
                    t)
  (my/claude--route evil-ghostel-undo (lambda (count) (my/claude-undo count)) t)
  (my/claude--route evil-open-below (lambda (&rest _) (my/claude-open-below)) t)
  (my/claude--route evil-open-above (lambda (&rest _) (my/claude-open-above)) t)
  (my/claude--route evil-join (lambda (beg end &rest _) (my/claude-join beg end)))
  (my/claude--route evil-upcase
                    (lambda (beg end &rest _) (my/claude-transform beg end #'upcase)))
  (my/claude--route evil-downcase
                    (lambda (beg end &rest _) (my/claude-transform beg end #'downcase)))
  (my/claude--route evil-invert-case
                    (lambda (beg end &rest _)
                      (my/claude-transform beg end #'my/claude--invert-case)))
  (advice-add 'evil-apply-on-block :around #'my/claude-apply-on-block-a)
  ;; Yanks (y, and the text d and c save) leave out "❯ " and the indent.
  (advice-add 'ghostel--filter-buffer-substring :around #'my/claude-filter-text-a)
  (add-hook 'evil-insert-state-entry-hook #'my/claude-cursor-to-point-h))
