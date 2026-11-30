;;; cli.el -*- lexical-binding: t; -*-
;; Loaded by Doom's `doom' command-line tool (not by Emacs itself).

;; Keep app/session-specific variables out of Doom's envvar file. `doom sync'
;; (and `doom env') snapshot the shell's environment into a file that Emacs
;; loads at startup. If that runs inside a Claude Code session (desktop app,
;; terminal panel, or Claude running it for you), the snapshot captures that
;; session's private CLAUDE_* variables. Every `claude' started from Emacs then
;; thinks it's a sub-session of that old session and doesn't save its own
;; conversation history (so `claude --continue' finds nothing).
(with-eval-after-load "doom-env"
  (setq doom-env-deny
        (append '(;; Claude Code / Claude desktop app session state
                  "^CLAUDE" "^ANTHROPIC_" "^DISABLE_AUTOUPDATER$"
                  "^DISABLE_MICROCOMPACT$" "^FORCE_CODE_TERMINAL$"
                  "^MCP_" "^API_TIMEOUT_MS$" "^BAGGAGE$" "^BUN_"
                  "^TERM_PROGRAM\\(_VERSION\\)?$"
                  ;; per-shell / per-launch state that goes stale
                  "^EMACS_GHOSTEL_PATH$" "^STARSHIP_SESSION_KEY$"
                  "^DESKTOP_STARTUP_ID$" "^INVOCATION_ID$" "^JOURNAL_STREAM$"
                  "^MEMORY_PRESSURE_")
                doom-env-deny)))
