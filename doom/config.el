;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; Place your private configuration here! Remember, you do not need to run 'doom
;; sync' after modifying this file!


;; Some functionality uses this to identify you, e.g. GPG configuration, email
;; clients, file templates and snippets. It is optional.
;; (setq user-full-name "John Doe"
;;       user-mail-address "john@doe.com")

;; Doom exposes five (optional) variables for controlling fonts in Doom:
;;
;; - `doom-font' -- the primary font to use
;; - `doom-variable-pitch-font' -- a non-monospace font (where applicable)
;; - `doom-big-font' -- used for `doom-big-font-mode'; use this for
;;   presentations or streaming.
;; - `doom-symbol-font' -- for symbols
;; - `doom-serif-font' -- for the `fixed-pitch-serif' face
;;
;; See 'C-h v doom-font' for documentation and more examples of what they
;; accept. For example:
;;
;;(setq doom-font (font-spec :family "Fira Code" :size 12 :weight 'semi-light)
;;      doom-variable-pitch-font (font-spec :family "Fira Sans" :size 13))
;;
;; If you or Emacs can't find your font, use 'M-x describe-font' to look them
;; up, `M-x eval-region' to execute elisp code, and 'M-x doom/reload-font' to
;; refresh your font settings. If Emacs still can't find your font, it likely
;; wasn't installed correctly. Font issues are rarely Doom issues!

;; Icons: nerd-icons uses "Symbols Nerd Font Mono" (installed by install.sh),
;; which draws icons at full size. Also use it as the fallback for other
;; symbols, e.g. the starship prompt's icons inside a ghostel terminal.
(setq nerd-icons-font-family "Symbols Nerd Font Mono"
      doom-symbol-font (font-spec :family "Symbols Nerd Font Mono"))

;; There are two ways to load a theme. Both assume the theme is installed and
;; available. You can either set `doom-theme' or manually load a theme with the
;; `load-theme' function. This is the default:
;; Catppuccin, Latte flavour (the light one). The flavour must be set before
;; the theme loads. Other flavours: 'frappe, 'macchiato, 'mocha.
(setq catppuccin-flavor 'latte
      doom-theme 'catppuccin)
;; Easy-to-spot cursor: Latte's own is pale pink on near-white, and Doom turns
;; blinking off. Use Latte's strong red, blink forever (the default stops after
;; 10 blinks), and make the insert-state bar thicker.
(custom-set-faces! '(cursor :background "#d20f39"))
;; Evil applies its own saved copy of the cursor colour, which Doom takes at
;; depth -100 (before the line above has any effect), so correct it just after.
(add-hook! '(doom-load-theme-hook doom-after-modules-config-hook) :depth -99
  (defun my/evil-cursor-color-h ()
    (put 'cursor 'evil-normal-color "#d20f39")))
(setq blink-cursor-blinks 0)
(blink-cursor-mode 1)
(after! evil
  (setq evil-insert-state-cursor '(bar . 4)))

;; SPC TAB TAB: make the current workspace stand out. By default it's light gray
;; on almost the same light gray.
(custom-set-faces!
  '(+workspace-tab-selected-face
    :background "#1e66f5" :foreground "#eff1f5" :weight bold))

;; A Lavender border around the window you're in.
(load! "window-border")

;; Specify both a dark and light theme, like so and Doom will choose which one
;; to load based on your system light/dark setting:
;;
;;   (setq doom-theme '(doom-one   . doom-one-light))   ; (DARK . LIGHT)
;;
;; If you want more pro-active theme switching based on OS light/dark mode, look
;; up the `auto-dark' package.

;; This determines the style of line numbers in effect. If set to `nil', line
;; numbers are disabled. For relative line numbers, set this to `relative'.
(setq display-line-numbers-type 'relative)

;; If you use `org' and don't want your org files in the default location below,
;; change `org-directory'. It must be set before org loads!
(setq org-directory "~/org/")


;; Whenever you reconfigure a package, make sure to wrap your config in an
;; `with-eval-after-load' block, otherwise Doom's defaults may override your
;; settings. E.g.
;;
;;   (with-eval-after-load 'PACKAGE
;;     (setq x y))
;;
;; The exceptions to this rule:
;;
;;   - Setting file/directory variables (like `org-directory')
;;   - Setting variables which explicitly tell you to set them before their
;;     package is loaded (see 'C-h v VARIABLE' to look them up).
;;   - Setting doom variables (which start with 'doom-' or '+').
;;
;; Here are some additional functions/macros that will help you configure Doom.
;;
;; - `load!' for loading external *.el files relative to this one
;; - `add-load-path!' for adding directories to the `load-path', relative to
;;   this file. Emacs searches the `load-path' when you load packages with
;;   `require' or `use-package'.
;; - `map!' for binding new keys
;;
;; To get information about any of these functions/macros, move the cursor over
;; the highlighted symbol at press 'K' (non-evil users must press 'C-c c k').
;; This will open documentation for it, including demos of how they are used.
;; Alternatively, use `C-h o' to look up a symbol (functions, variables, faces,
;; etc).
;;
;; You can also try 'gd' (or 'C-c c d') to jump to their definition and see how
;; they are implemented.

;; Terminal (ghostel): download the prebuilt native module on first use instead
;; of asking each time (compiling it yourself would need Zig).
(after! ghostel
  (setq ghostel-module-auto-install 'download))

;; SPC b b: next to each terminal, show what it's running (only while a program
;; runs, e.g. "htop") and which directory it's in, so you can tell the
;; *ghostel*<N> buffers apart. Claude Code terminals show their session's topic
;; instead. Read fresh each time the list opens, from the terminal itself, so
;; no shell setup is needed. Also, paths in the list start at the same column
;; (marginalia lines up their ends instead).
(defun my/ghostel-running-command (buffer)
  "Command line of the program running in ghostel BUFFER, or nil at a prompt."
  (with-current-buffer buffer
    (when-let* (((ghostel-command-running-p))
                (fg (ghostel-foreground-pid))
                ((not (eql fg ghostel--pid)))    ; not the shell itself
                (attrs (process-attributes fg)))
      (or (alist-get 'args attrs) (alist-get 'comm attrs)))))

(after! marginalia
  (defun my/marginalia--path (path)
    "PATH, shortened from the left when too long, without padding.
Marginalia pads paths on the left so that they end at the same column;
without the padding they start at the same column instead. Shortening
from the left keeps the file name."
    (let ((max (round (* 0.5 marginalia-field-width))))
      (if (> (string-width path) max)
          (marginalia--truncate path (- max))
        path)))

  (defun my/marginalia--ghostel-status (buffer)
    "Status columns for ghostel BUFFER, as `marginalia--buffer-status' makes
them (flags, size, then 20 columns for the mode), with what the terminal is
running, or Claude's session topic, in the mode's place."
    (let* ((claude (with-current-buffer buffer
                     (and (bound-and-true-p claude-code-ide--session)
                          ghostel-title)))
           (running (and (not claude) (my/ghostel-running-command buffer)))
           (label (or claude running
                      (format-mode-line (buffer-local-value 'mode-name buffer)
                                        nil nil buffer)))
           (face (cond (claude 'marginalia-documentation)
                       (running 'marginalia-modified)
                       (t 'marginalia-mode))))
      (format-mode-line
       `((:propertize "%1*%1+%1@" face marginalia-modified)
         marginalia-separator
         (7 (:propertize "%I" face marginalia-size))
         marginalia-separator
         (20 (-20 (:propertize ,(string-replace "%" "%%" label) face ,face))))
       nil nil buffer)))

  (defun my/marginalia-annotate-buffer (cand)
    "Like `marginalia-annotate-buffer', but tell ghostel terminals apart and
start every path at the same column."
    (when-let* ((buffer (or (and (stringp cand)
                                 (get-text-property 0 'uniquify-orig-buffer cand))
                            (get-buffer cand))))
      (if (not (buffer-live-p buffer))
          (marginalia--fields ("(dead buffer)" :face 'error))
        (let ((ghostel (eq (buffer-local-value 'major-mode buffer) 'ghostel-mode)))
          (marginalia--fields
           ((if ghostel
                (my/marginalia--ghostel-status buffer)
              (marginalia--buffer-status buffer)))
           ((my/marginalia--path
             (if ghostel
                 (abbreviate-file-name
                  (directory-file-name
                   (buffer-local-value 'default-directory buffer)))
               (marginalia--buffer-file buffer)))
            :face 'marginalia-file-name))))))

  (dolist (category '(buffer project-buffer))
    (add-to-list 'marginalia-annotators
                 `(,category my/marginalia-annotate-buffer
                             marginalia-annotate-buffer builtin none))))

;; Reload a file's buffer automatically when it changes on disk (e.g. edited by
;; Claude, git checkout, a formatter). Buffers with unsaved edits are left alone.
(setq auto-revert-verbose nil                       ; no "Reverting buffer" spam
      auto-revert-avoid-polling t                   ; use file notifications
      global-auto-revert-non-file-buffers t)        ; also refresh dired
(global-auto-revert-mode 1)

;; Claude Code IDE (see packages.el). SPC o c opens its menu.
(use-package! claude-code-ide
  :commands (claude-code-ide-menu claude-code-ide)
  :config
  (setq claude-code-ide-terminal-backend 'ghostel)   ; smoothest backend per README
  ;; Don't let Claude evaluate Elisp inside Emacs (it bypasses Claude Code's
  ;; Bash permission rules and sandbox). Set to t to allow it again.
  (setq claude-code-ide-enable-execute-code nil)
  (claude-code-ide-emacs-tools-setup))               ; expose xref/project/imenu tools

(map! :leader
      :desc "Claude Code" "o c" #'claude-code-ide-menu)

;; claude-code-ide only resizes the Claude terminal when the window's WIDTH
;; changes (`claude-code-ide-prevent-reflow-glitch'), because a resize makes
;; Claude repaint and ghostel then copies old output into the scrollback again.
;; Side effect: when the window gets taller (e.g. a split below it closes) the
;; terminal keeps its old row count and looks too short. SPC o C makes every
;; Claude window in this frame fill its space again.
(defun my/claude-code-fit-windows ()
  "Resize each visible Claude Code terminal to fill its window."
  (interactive)
  (let (fitted)
    (dolist (win (window-list))
      (with-current-buffer (window-buffer win)
        (when (and (bound-and-true-p claude-code-ide--session)
                   (eq major-mode 'ghostel-mode))
          ;; Pretend the terminal was never sized, so the filter lets the
          ;; height through this one time.
          (let ((claude-code-ide--ghostel-sized nil))
            (ghostel--adjust-size win t))
          (setq fitted t))))
    (unless fitted
      (user-error "No Claude Code window in this frame"))))

(map! :leader
      :desc "Fit Claude window" "o C" #'my/claude-code-fit-windows)

;; Vim editing in Claude Code's prompt box (d, c, x, p, i, a, o, u and more).
(load! "claude-vim")

;; Desktop notifications from Claude Code sessions (claude/hooks/notify.sh in
;; the dotfiles calls `my/claude-notify' through emacsclient). Clicking one
;; brings Emacs forward and jumps to that session's Claude window.
;;
;; How the click is detected: GNOME doesn't let an app raise its own window
;; when a notification is clicked. But for a notification that names its app
;; (`:desktop-entry') and has no click action of its own, GNOME raises the app
;; itself and then reports the notification as `dismissed'. So: dismissed +
;; an Emacs frame gaining focus within 2 seconds = it was clicked.
(require 'notifications)

(defvar my/claude-notification-ids (make-hash-table :test 'eq)
  "Claude buffer -> id of its last notification, so a new one replaces it.")

;; Once Emacs has focus, GNOME also dismisses every other Emacs notification
;; still in the tray, and the clicked one is reported first. Without this
;; check each of those would jump too, and the last one (usually the workspace
;; you left) would win.
(defvar my/claude--last-dismissed 0
  "`float-time' of the last dismissal that triggered a jump.")

(defun my/claude--session-buffer (pid dir)
  "Return the Claude Code buffer whose CLI is an ancestor of process PID.
Fall back to the session whose project directory contains DIR."
  (when (boundp 'claude-code-ide-mcp--sessions)
    (let ((by-pid (make-hash-table)) by-dir)
      (maphash
       (lambda (_ s)
         (let ((buf (claude-code-ide-mcp-session-buffer s))
               (proc (claude-code-ide-mcp-session-process s))
               (root (claude-code-ide-mcp-session-project-dir s)))
           (when (buffer-live-p buf)
             (when (process-live-p proc)
               (puthash (process-id proc) buf by-pid))
             (when (and root (not (string-empty-p dir))
                        (string-prefix-p
                         (file-name-as-directory (file-truename root))
                         (file-name-as-directory (file-truename dir)))
                        (or (null by-dir) (> (length root) (length (car by-dir)))))
               (setq by-dir (cons root buf))))))
       claude-code-ide-mcp--sessions)
      ;; Walk up from the hook script: script -> shell -> ... -> Claude CLI.
      (or (cl-loop repeat 10
                   while (and pid (> pid 1))
                   thereis (gethash pid by-pid)
                   do (setq pid (alist-get 'ppid (process-attributes pid))))
          (cdr by-dir)))))

(defun my/claude-jump-to (buffer)
  "Show BUFFER (a Claude Code terminal): its workspace, then its window."
  (when (buffer-live-p buffer)
    (when (and (bound-and-true-p persp-mode) (fboundp '+workspace-list))
      (when-let* ((ws (cl-find-if (lambda (p) (persp-contain-buffer-p buffer p))
                                  (+workspace-list)))
                  (name (persp-name ws)))
        (unless (equal name (+workspace-current-name))
          (+workspace-switch name))))
    (select-window (or (get-buffer-window buffer)
                       (claude-code-ide--display-buffer-in-side-window buffer)))))

(defun my/claude--jump-when-focused (buffer)
  "Jump to BUFFER if an Emacs frame gets focus within 2 seconds."
  (let* ((deadline (+ (float-time) 2))
         (timer nil))
    (setq timer
          (run-with-timer
           0 0.1
           (lambda ()
             (let ((frame (cl-find-if (lambda (f) (eq (frame-focus-state f) t))
                                      (frame-list))))
               (cond (frame
                      (cancel-timer timer)
                      (select-frame frame)
                      (my/claude-jump-to buffer))
                     ((> (float-time) deadline)
                      (cancel-timer timer)))))))))

;; GNOME holds back normal banners while a window is fullscreen and shows only
;; critical ones, so "finished" would stay hidden until you left Emacs.
(defun my/claude--emacs-fullscreen-p ()
  "Non-nil when the focused Emacs frame is fullscreen."
  (cl-some (lambda (f)
             (and (eq (frame-focus-state f) t)
                  (memq (frame-parameter f 'fullscreen) '(fullboth fullscreen))))
           (frame-list)))

(defun my/claude-notify (pid dir event type message)
  "Show a desktop notification for a Claude Code hook EVENT.
PID is the hook script's process, DIR the session's working directory,
TYPE the notification type and MESSAGE its text (Notification events)."
  (let* ((buffer (my/claude--session-buffer pid dir))
         (project (file-name-nondirectory (directory-file-name dir)))
         (looking (and buffer
                       (eq (frame-focus-state) t)
                       (eq (window-buffer (selected-window)) buffer))))
    (pcase-let ((`(,title ,body ,urgency)
                 (pcase event
                   ("Stop" (list (format "✅ %s: finished" project)
                                 "Claude is done and waiting for you."
                                 (if (my/claude--emacs-fullscreen-p)
                                     'critical 'normal)))
                   ;; "idle" fires a minute after Stop; that one already told you.
                   ((and "Notification" (guard (not (equal type "idle_prompt"))))
                    (list (format "🔔 %s: needs your input" project)
                          (if (string-empty-p message)
                              "Claude is waiting for you."
                            message)
                          'critical)))))   ; critical: stays until dismissed
      ;; No notification while you're already looking at that Claude window.
      (when (and title (not looking))
        (let ((id (notifications-notify
                   :title title :body body :urgency urgency
                   :app-name "Claude Code" :desktop-entry "emacs"
                   :replaces-id (and buffer (gethash buffer my/claude-notification-ids))
                   :on-close (lambda (_id reason)
                               (when (and buffer (eq reason 'dismissed)
                                          (> (- (float-time) my/claude--last-dismissed) 1))
                                 (setq my/claude--last-dismissed (float-time))
                                 (my/claude--jump-when-focused buffer))))))
          (when buffer
            (puthash buffer id my/claude-notification-ids)))))
    nil))

;; agent-shell (see packages.el). SPC o i starts or reuses an agent;
;; C-u SPC o i starts a new one.
(use-package! agent-shell
  :commands (agent-shell agent-shell-opencode-start-agent)
  :config
  (require 'acp)
  ;; opencode lives in ~/.opencode/bin; make sure Emacs finds it even without
  ;; a fresh `doom sync --env'.
  (add-to-list 'exec-path (expand-file-name "~/.opencode/bin/")))

(map! :leader
      :desc "AI agent (any)" "o i" #'agent-shell)

;; gptel (Doom's :tools llm module): chat, explain and rewrite with any LLM.
;; SPC o l l opens a chat, SPC o l r rewrites the selection, SPC o l m switches
;; model. The default is local (Ollama), so nothing leaves this machine unless
;; you pick a cloud model.
;; Ollama is not started automatically: `systemctl --user start ollama' first.
;;
;; Cloud API keys are read from ~/.authinfo.gpg when first used, never from this
;; repo. Add a line for each provider you want:
;;   machine api.openai.com login apikey password sk-...
;;   machine api.anthropic.com login apikey password sk-ant-...
;;   machine generativelanguage.googleapis.com login apikey password ...
;;   machine openrouter.ai login apikey password sk-or-...
(after! gptel
  ;; Keep in step with `ollama list'.
  (setq gptel-model 'lfm2.5:8b
        gptel-backend (gptel-make-ollama "Ollama"
                        :host "localhost:11434"
                        :stream t
                        :models '(lfm2.5:8b qwen3.5:4b)))
  ;; "ChatGPT" is built into gptel. These add the others.
  (gptel-make-anthropic "Claude" :stream t :key #'gptel-api-key-from-auth-source)
  (gptel-make-gemini "Gemini" :stream t :key #'gptel-api-key-from-auth-source)
  ;; One key, many vendors. Add any model id from https://openrouter.ai/models
  (gptel-make-openai "OpenRouter"
    :host "openrouter.ai"
    :endpoint "/api/v1/chat/completions"
    :stream t
    :key #'gptel-api-key-from-auth-source
    :models '(openrouter/auto)))

;; tell projectile that dir in the repos dir is the path it needs to treate as a projects.
(setq projectile-project-search-path '("~/repos/"))

;; Projectile caches "not a project" for any folder it has looked at, so a folder
;; opened before `git init' stays "not a project" until Emacs restarts. Forget
;; those cached "not a project" answers (stored as `none') whenever a project is
;; added (`SPC p a'); cached roots that were found stay.
(after! projectile
  (defadvice! my/projectile-forget-cached-roots-a (&rest _)
    :before #'projectile-add-known-project
    (maphash (lambda (key value)
               (when (eq value 'none)
                 (remhash key projectile-project-root-cache)))
             projectile-project-root-cache)))

;; ── Coding ───────────────────────────────────────────────────────────────────

;; No automatic formatting, in any language: the `format' module is enabled
;; without +onsave (format by hand with SPC c f), and LSP servers may not
;; reformat code as you type or when you paste.
(setq +format-on-save-disabled-modes t)   ; belt and braces: off in every mode

;; mise tools (node, npm, tsc, language servers): put mise's shims first on
;; Emacs' PATH. Emacs started from the GNOME launcher doesn't read ~/.zshrc, so
;; without this lsp-mode can't find the servers and offers to npm-install its
;; own copies with the system npm.
(let ((shims (expand-file-name "~/.local/share/mise/shims")))
  (when (file-directory-p shims)
    (add-to-list 'exec-path shims)
    (unless (member shims (split-string (or (getenv "PATH") "") path-separator))
      (setenv "PATH" (concat shims path-separator (getenv "PATH"))))))

;; lsp-mode sends `"inlineCompletion": null' in its client capabilities, which
;; TypeScript 7's Go server (`tsc --lsp') rejects with "null value is not
;; allowed for field inlineCompletion". Send an empty object {} instead.
(defun my/lsp-inline-completion-not-null (caps)
  (mapcar (lambda (section)
            (if (eq (car section) 'textDocument)
                (cons 'textDocument
                      (mapcar (lambda (cap)
                                (if (and (eq (car cap) 'inlineCompletion)
                                         (null (cdr cap)))
                                    (cons 'inlineCompletion (make-hash-table))
                                  cap))
                              (cdr section)))
              section))
          caps))
(advice-add 'lsp--client-capabilities
            :filter-return #'my/lsp-inline-completion-not-null)

(after! lsp-mode
  (setq lsp-enable-on-type-formatting nil
        lsp-enable-indentation nil))      ; = indent with Emacs' own rules

;; Python language server: pyrefly (installed by install.sh via pipx).
;; lsp-mode has no built-in pyrefly client, so register one, and switch off the
;; other Python servers so pyrefly is always the one that starts.
(after! lsp-mode
  (lsp-register-client
   (make-lsp-client :new-connection (lsp-stdio-connection '("pyrefly" "lsp"))
                    :activation-fn (lsp-activate-on "python")
                    :priority 10         ; highest wins in lsp-mode
                    :server-id 'pyrefly))
  (setq lsp-disabled-clients
        (append '(pyls pylsp mspyls pyright ty-ls) lsp-disabled-clients)))

;; JS / TS language server: TypeScript 7's own `tsc --lsp` (installed by mise),
;; which lsp-mode knows as `tsgo'. typescript-language-server is not used: it
;; needs the old tsserver that TypeScript 7 no longer ships.
(after! lsp-mode
  (setq lsp-clients-tsgo-path "tsc")
  (add-to-list 'lsp-disabled-clients 'ts-ls))

;; Python: indent with real tabs, shown 4 columns wide. (An existing file that
;; already uses spaces keeps spaces, so it doesn't end up mixed.)
(add-hook! 'python-base-mode-hook
  (setq-local indent-tabs-mode t
              tab-width 4
              python-indent-offset 4))

;; Open links and previews (e.g. markdown `SPC m p') in Brave. Snap Firefox
;; can't read the preview file Emacs writes to /tmp, so it shows "file not found".
(setq browse-url-browser-function #'browse-url-generic
      browse-url-generic-program "brave-browser")
