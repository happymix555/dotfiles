---
name: human-review
description: Open a local web page where the user reviews a code change themselves, with files ranked by risk, notes on what to check, and line comments they can copy back. Use when the user asks for a review page or review UI, or wants to read through a diff on their own. Not for reviews done by the agent.
---

# Open a review page for the user

Everything stays on this machine. Serve on `127.0.0.1` only, and never upload the page or its data.

## 1. Set up

Replace `<skill-dir>` with the folder that contains this file.

```sh
sh <skill-dir>/scripts/fetch-viewer.sh   # does nothing if the viewer is already there
OUT="$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/human-review.XXXXXX")"
mkdir "$OUT/diffs" "$OUT/files"
cp ~/.local/share/human-review/index.html "$OUT/"
echo "$OUT"
```

Shell variables may not survive to the next command, so reuse the printed path. Do not edit `index.html`.

## 2. Export the diffs

Use the base the user names, otherwise the default branch. This includes committed and uncommitted work:

```sh
BASE="$(git merge-base <base> HEAD)"
git diff --name-status "$BASE"
git ls-files --others --exclude-standard
git diff "$BASE" -- path/to/file > "$OUT/diffs/1.diff"
```

Copy each untracked text file that belongs to the change to `$OUT/files/<rank>.txt`. Leave out secrets, binaries, and generated files, and tell the user what you left out.

Rank the files by what a bug in them would cost. Security, memory safety, data storage, concurrency, and public interfaces come first. Tests and documentation come last.

## 3. Write `review.json`

Follow [the manifest format](references/manifest.md). Read the code before you write about it. The notes must say something specific to this change, such as "check that `len` is validated before the `memcpy`", not "check error handling".

## 4. Serve it

Run this in the background. If the port is taken, try the next one.

```sh
busybox httpd -f -p 127.0.0.1:8765 -h "$OUT"
```

If `busybox` is missing, use `python3 -m http.server 8765 --bind 127.0.0.1 --directory "$OUT"`.

Check that `/`, `/review.json`, and every diff return HTTP 200. Then give the user the link and the ranked file list with one sentence for each file. Tell them that **Copy Review Notes** copies their comments, ready to paste back here.

## 5. Act on the notes

When the user pastes their notes, handle each one. Then export the diffs and `review.json` again into the same folder and ask the user to refresh the page. When the user is done, stop the server you started and delete the folder.
