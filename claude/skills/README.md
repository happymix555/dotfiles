# Skills

`install.sh` links each folder here into `~/.claude/skills`. Claude Code and opencode both read that directory.

Inspired by [vtno/skills](https://github.com/vtno/skills), adjusted for this setup. In a repository without a GitHub remote, every skill stays local: no push, no pull request, no upload.

| Skill | Source |
| --- | --- |
| `implement`, `engineering-rules`, `human-review` | Written here, following the ideas in vtno/skills. |
| `two-axis-review` | Modified from `code-review` in [mattpocock/skills](https://github.com/mattpocock/skills), MIT. Renamed because Claude Code has its own `/code-review`. |
| `technical-writing`, `unslop` | Modified from pstack in [cursor/plugins](https://github.com/cursor/plugins), MIT. |

The `human-review` web page is not stored here because vtno/skills has no license for it. `human-review/scripts/fetch-viewer.sh` downloads a pinned, checksummed copy to `~/.local/share/human-review/`.
