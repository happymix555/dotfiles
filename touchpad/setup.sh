#!/usr/bin/env bash
# macOS-style three-finger drag on Ubuntu 24.04 (GNOME 46, Wayland), with
# GNOME's own touchpad swipes moved to four fingers. Safe to run again.
#
#   - builds github.com/lmr97/linux-3-finger-drag into ~/.local/bin
#   - sudo: lets the `input` group use /dev/uinput, adds you to `input`,
#     installs the FocalTech touchpad quirk to /etc/libinput/
#   - links its config, its systemd user service and the four-finger-gestures
#     GNOME extension from this folder
#
# Reboot afterwards: the group change only reaches the systemd user manager
# (which runs the service) once it restarts, and a quick log out/in keeps it.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HOME/repos/linux-3-finger-drag"
REPO_URL="https://github.com/lmr97/linux-3-finger-drag"
REV="ae22def"          # tested revision (v2.0.0); change to update
EXT_UUID="four-finger-gestures@dotfiles"

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

link() {  # link <target> <link path>; an existing real file is kept as .backup
    mkdir -p "$(dirname "$2")"
    if [[ -e "$2" && ! -L "$2" ]]; then
        mv "$2" "$2.backup-$(date +%Y%m%d%H%M%S)"
    fi
    ln -sfn "$1" "$2"
}

# ── 1. Build ─────────────────────────────────────────────────────────────────
step "Building linux-3-finger-drag ($REV)"
[[ -d "$SRC/.git" ]] || git clone "$REPO_URL" "$SRC"
git -C "$SRC" fetch --quiet origin
git -C "$SRC" checkout --quiet "$REV"
cargo build --release --manifest-path "$SRC/Cargo.toml"
install -Dm755 "$SRC/target/release/linux-3-finger-drag" "$HOME/.local/bin/linux-3-finger-drag"

# ── 2. System permissions (sudo) ─────────────────────────────────────────────
step "Setting up /dev/uinput access, the input group and the touchpad quirk (asks for your password)"
echo 'KERNEL=="uinput", GROUP="input", MODE="0660", TAG+="uaccess"' \
    | sudo tee /etc/udev/rules.d/60-uinput.rules >/dev/null
sudo install -Dm644 "$HERE/local-overrides.quirks" /etc/libinput/local-overrides.quirks
sudo gpasswd --add "$USER" input >/dev/null
sudo udevadm control --reload-rules
sudo udevadm trigger --subsystem-match=misc --sysname-match=uinput

# ── 3. Config, service, GNOME extension ──────────────────────────────────────
step "Linking config, service and GNOME extension"
link "$HERE/3fd-config.json"          "$HOME/.config/linux-3-finger-drag/3fd-config.json"
link "$HERE/three-finger-drag.service" "$HOME/.config/systemd/user/three-finger-drag.service"
link "$HERE/$EXT_UUID"                "$HOME/.local/share/gnome-shell/extensions/$EXT_UUID"

systemctl --user daemon-reload
systemctl --user enable three-finger-drag.service

# GNOME on Wayland only discovers new extensions at login, so turn it on in
# the settings directly; it loads on the next login.
enabled="$(gsettings get org.gnome.shell enabled-extensions)"
if [[ "$enabled" != *"'$EXT_UUID'"* ]]; then
    if [[ "$enabled" == "@as []" || "$enabled" == "[]" ]]; then
        gsettings set org.gnome.shell enabled-extensions "['$EXT_UUID']"
    else
        gsettings set org.gnome.shell enabled-extensions "${enabled%]}, '$EXT_UUID']"
    fi
fi

if id -nG | tr ' ' '\n' | grep -qx input; then
    systemctl --user restart three-finger-drag.service
    step "Done. Three-finger drag is running; reboot once for 4-finger GNOME gestures."
else
    step "Done. Reboot: then three-finger drag and 4-finger GNOME gestures both work."
fi
