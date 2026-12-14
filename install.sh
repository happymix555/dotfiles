#!/usr/bin/env bash
# Set up zsh + Doom Emacs on Ubuntu 24.04 (GNOME Terminal).
# Safe to run again: finished steps are skipped, and any existing config file
# is moved to <file>.backup-<date> before being replaced by a link.
set -euo pipefail

DOTFILES="$(cd "$(dirname "$0")" && pwd)"

case "$DOTFILES" in
    */.claude/worktrees/*)
        echo "This copy is a temporary worktree; links into it would break later."
        echo "Run install.sh from the main checkout (e.g. ~/repos/dotfiles) instead."
        exit 1 ;;
esac

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
note() { printf '    %s\n' "$*"; }

# ── 1. Packages ───────────────────────────────────────────────────────────────
APT_PACKAGES=(
    # shell
    zsh zsh-autosuggestions zsh-syntax-highlighting
    fzf zoxide eza bat fd-find ripgrep
    # helpers used below
    git curl unzip xz-utils fontconfig
    jq libnotify-bin                # Claude Code notification hook (jq, notify-send)
    # Emacs (pgtk = native Wayland build). Doom's ghostel terminal downloads
    # its prebuilt native module on first use, so no build tools are needed.
    emacs-pgtk
    # programming languages + their language servers (used by Doom's +lsp)
    build-essential clangd          # C / C++
    python3 python3-venv pipx       # Python (mise installs pyrefly with pipx)
    golang-go gopls                 # Go
    rustup                          # Rust (toolchain installed below)
    shellcheck                      # shell script checking
)
step "Installing apt packages (asks for your password)"
sudo apt-get update
sudo apt-get install -y "${APT_PACKAGES[@]}"

# ── 2. Starship prompt (not in Ubuntu 24.04's apt) ───────────────────────────
mkdir -p "$HOME/.local/bin"
if command -v starship >/dev/null || [[ -x "$HOME/.local/bin/starship" ]]; then
    step "Starship already installed"
else
    step "Installing starship into ~/.local/bin"
    curl -fsSL https://starship.rs/install.sh | sh -s -- --yes --bin-dir "$HOME/.local/bin"
fi

# ── 3. Nerd Font (icons in the prompt and in eza) ─────────────────────────────
FONT_NAME="JetBrainsMono Nerd Font Mono"
if fc-list | grep -qi "JetBrainsMono Nerd Font"; then
    step "JetBrainsMono Nerd Font already installed"
else
    step "Installing JetBrainsMono Nerd Font into ~/.local/share/fonts"
    tmp="$(mktemp -d)"
    curl -fsSL -o "$tmp/JetBrainsMono.tar.xz" \
        https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz
    mkdir -p "$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
    tar -xJf "$tmp/JetBrainsMono.tar.xz" -C "$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
    rm -rf "$tmp"
    fc-cache -f >/dev/null
fi

# Symbols-only Nerd Font: full-size icons for Emacs (nerd-icons' default font)
if fc-list | grep -qi "Symbols Nerd Font"; then
    step "Symbols Nerd Font already installed"
else
    step "Installing Symbols Nerd Font into ~/.local/share/fonts"
    tmp="$(mktemp -d)"
    curl -fsSL -o "$tmp/NerdFontsSymbolsOnly.tar.xz" \
        https://github.com/ryanoasis/nerd-fonts/releases/latest/download/NerdFontsSymbolsOnly.tar.xz
    mkdir -p "$HOME/.local/share/fonts/SymbolsNerdFont"
    tar -xJf "$tmp/NerdFontsSymbolsOnly.tar.xz" -C "$HOME/.local/share/fonts/SymbolsNerdFont" \
        SymbolsNerdFont-Regular.ttf SymbolsNerdFontMono-Regular.ttf LICENSE
    rm -rf "$tmp"
    fc-cache -f >/dev/null
fi

# ── 4. GNOME Terminal: use that font ──────────────────────────────────────────
if profile="$(gsettings get org.gnome.Terminal.ProfilesList default 2>/dev/null)"; then
    step "Setting GNOME Terminal font to '$FONT_NAME 13'"
    profile="${profile//\'/}"
    schema="org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:$profile/"
    gsettings set "$schema" use-system-font false
    gsettings set "$schema" font "$FONT_NAME 13"
else
    step "GNOME Terminal not found, skipping font setting"
fi

# ── 4b. Rust toolchain (rustup is the standard way to manage Rust) ──────────
step "Installing Rust toolchain + rust-analyzer"
rustup default stable >/dev/null
rustup component add rust-analyzer

# ── 5. Link config files ──────────────────────────────────────────────────────
link() {
    local src="$DOTFILES/$1" dst="$2"
    mkdir -p "$(dirname "$dst")"
    if [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]]; then
        note "ok      $dst"
        return
    fi
    if [[ -e "$dst" || -L "$dst" ]]; then
        local backup="$dst.backup-$(date +%Y%m%d-%H%M%S)"
        mv "$dst" "$backup"
        note "backup  $dst -> $backup"
    fi
    ln -s "$src" "$dst"
    note "linked  $dst -> $src"
}
step "Linking config files"
link zsh/zshrc              "$HOME/.zshrc"
link starship/starship.toml "$HOME/.config/starship.toml"
# Your Doom config (init.el, config.el, packages.el). Linked before Doom is
# installed below, so `doom install` uses it instead of generating a default.
link doom                   "$HOME/.config/doom"
link mise/config.toml       "$HOME/.config/mise/config.toml"
link claude/hooks/notify.sh "$HOME/.claude/hooks/notify.sh"
link opencode/opencode.json "$HOME/.config/opencode/opencode.json"
# Agent skills. opencode reads ~/.claude/skills too, so one link serves both.
for skill in "$DOTFILES"/claude/skills/*/; do
    name="$(basename "$skill")"
    link "claude/skills/$name" "$HOME/.claude/skills/$name"
done
"$DOTFILES/claude/skills/human-review/scripts/fetch-viewer.sh" ||
    note "Could not download the human-review page; the skill retries when used"

# ── 5a. Claude Code: register the notification hook ─────────────────────────
# ~/.claude/settings.json isn't linked (Claude Code writes to it, and it holds
# per-machine settings), so add the hook entries to it instead. Entries that
# are already there are left alone; nothing else in the file changes.
CLAUDE_SETTINGS="$HOME/.claude/settings.json"
# shellcheck disable=SC2016  # literal $HOME: the hook command expands it itself
HOOK_CMD='$HOME/.claude/hooks/notify.sh'
step "Registering the Claude Code notification hook in $CLAUDE_SETTINGS"
[[ -s "$CLAUDE_SETTINGS" ]] || echo '{}' > "$CLAUDE_SETTINGS"
tmp="$(mktemp)"
jq --arg cmd "$HOOK_CMD" '
  reduce ("Stop", "Notification") as $event (.;
    if any(.hooks[$event][]?.hooks[]?; .command == $cmd) then .
    else .hooks[$event] += [{hooks: [{type: "command", command: $cmd}]}]
    end)
' "$CLAUDE_SETTINGS" > "$tmp"
if cmp -s "$tmp" "$CLAUDE_SETTINGS"; then
    rm "$tmp"
    note "ok      Stop + Notification hooks already registered"
else
    cp "$CLAUDE_SETTINGS" "$CLAUDE_SETTINGS.backup-$(date +%Y%m%d-%H%M%S)"
    mv "$tmp" "$CLAUDE_SETTINGS"
    note "added   Stop + Notification hooks"
fi

# ── 5b. mise: Node.js + language servers (see mise/config.toml) ─────────────
# mise installs and updates Node and the npm/pipx tools listed in its config,
# so no versions are hardcoded here. Later updates: `mise upgrade`.
if [[ -x "$HOME/.local/bin/mise" ]] || command -v mise >/dev/null; then
    step "mise already installed"
else
    step "Installing mise into ~/.local/bin"
    curl -fsSL https://mise.run | sh
fi
MISE="$(command -v mise || echo "$HOME/.local/bin/mise")"
step "Installing tools from mise/config.toml (Node LTS, language servers)"
"$MISE" install --yes
"$MISE" prune --yes >/dev/null || true

# ── 5c. Ollama: local LLMs for Emacs (gptel and OpenCode) ────────────────────
# Only linked, never enabled: Ollama doesn't start at login. Start it when you
# want it with `systemctl --user start ollama` (and `stop` when done).
step "Setting up the Ollama user service (not started automatically)"
link ollama/ollama.service "$HOME/.config/systemd/user/ollama.service"
systemctl --user daemon-reload
note "Start it:            systemctl --user start ollama"
note "First time, then:    ollama pull lfm2.5:8b   (5.2 GB, default model)"

# ── 6. Make zsh the login shell ───────────────────────────────────────────────
ZSH_PATH="$(command -v zsh)"
if [[ "$(getent passwd "$USER" | cut -d: -f7)" == "$ZSH_PATH" ]]; then
    step "zsh is already your login shell"
else
    step "Making zsh your login shell (asks for your password)"
    chsh -s "$ZSH_PATH"
    note "Log out and back in for this to take effect."
fi

# ── 7. Doom Emacs ─────────────────────────────────────────────────────────────
if [[ -d "$HOME/.config/emacs" ]]; then
    step "Doom Emacs already present in ~/.config/emacs, syncing your config"
    "$HOME/.config/emacs/bin/doom" sync
else
    step "Installing Doom Emacs into ~/.config/emacs (takes a few minutes)"
    git clone --depth 1 https://github.com/doomemacs/doomemacs "$HOME/.config/emacs"
    "$HOME/.config/emacs/bin/doom" install
fi

step "Done."
note "Open a new terminal (or log out/in once) to start using zsh."
note "Then, from zsh, run:  doom sync --env   so Emacs sees the same PATH as your shell."
note "Laptop touchpad (3-finger drag, 4-finger GNOME swipes): run  touchpad/setup.sh"
