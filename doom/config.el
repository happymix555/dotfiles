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

;; tell projectile that dir in the repos dir is the path it needs to treate as a projects.
(setq projectile-project-search-path '("~/repos/"))

;; ── Coding ───────────────────────────────────────────────────────────────────

;; No automatic formatting, in any language: the `format' module is enabled
;; without +onsave (format by hand with SPC c f), and LSP servers may not
;; reformat code as you type or when you paste.
(setq +format-on-save-disabled-modes t)   ; belt and braces: off in every mode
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
