#!/bin/sh
# Download the human-review web page from vtno/skills. It has no license, so it
# is not kept in this repo. The commit and checksum are pinned: to update, read
# the new version first, then change both.
set -eu

COMMIT=c45e635abeadd50fb6b1949b65c58b97bb946840
SHA256=b4130df2154fca6014c376a82931f6b05f30ed6c4985a7efb3aba68f2dc70155
DEST="$HOME/.local/share/human-review/index.html"

matches() { [ -f "$1" ] && echo "$SHA256  $1" | sha256sum --check --status; }

if matches "$DEST"; then exit 0; fi

mkdir -p "$(dirname "$DEST")"
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
curl -fsSL -o "$tmp" "https://raw.githubusercontent.com/vtno/skills/$COMMIT/human-review/assets/index.html"
if ! matches "$tmp"; then
    echo "fetch-viewer: checksum mismatch, not installing" >&2
    exit 1
fi
cp "$tmp" "$DEST"
echo "fetch-viewer: installed $DEST"
