#!/usr/bin/env bash
# Desktop notification for Claude Code, naming the project, so you know which
# of several sessions needs you. install.sh links this to
# ~/.claude/hooks/notify.sh and registers it in ~/.claude/settings.json for:
#   Stop          -> "<project>: finished"
#   Notification  -> "<project>: needs your input"  (permission prompt, question)
#
# When Emacs is running (its server is up), Emacs sends the notification itself
# (`my/claude-notify' in doom/config.el): clicking it raises Emacs and jumps to
# that session's Claude window. Otherwise, e.g. Claude in a plain terminal, it
# falls back to notify-send.
# Reads the hook's JSON from stdin.

input=$(cat)

# Emacs: pass our PID so Emacs can find the Claude session we run under.
form=$(jq -r --argjson pid "$$" '
  "(my/claude-notify \($pid) \(.cwd // "" | @json) \(.hook_event_name // "" | @json) \(.notification_type // "" | @json) \(.message // "" | @json))"
' <<<"$input")
if timeout 3 emacsclient -e "$form" >/dev/null 2>&1; then
  exit 0
fi

# Fallback: plain desktop notification.
event=$(jq -r '.hook_event_name // empty' <<<"$input")
cwd=$(jq -r '.cwd // empty' <<<"$input")
project=$(basename "${cwd:-$PWD}")

case "$event" in
  Stop)
    title="✅ $project: finished"
    body="Claude is done and waiting for you."
    urgency=normal
    ;;
  Notification)
    type=$(jq -r '.notification_type // empty' <<<"$input")
    # "idle" fires a minute after Claude finished; Stop already told you.
    [[ "$type" == "idle_prompt" ]] && exit 0
    title="🔔 $project: needs your input"
    body=$(jq -r '.message // "Claude is waiting for you."' <<<"$input")
    urgency=critical   # stays on screen until you dismiss it
    ;;
  *)
    exit 0
    ;;
esac

notify-send --app-name="Claude Code" --urgency="$urgency" "$title" "$body"
