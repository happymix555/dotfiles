# Design: plan with Claude Code, execute with a cheaper model

Status: idea, nothing built yet (written 2026-12-16).

## Goal

Switch LLMs on a task the way you would hand work to a new developer:
Claude Code plans the task, a cheaper model (local Ollama or a cheap cloud
model) carries out each step, and Claude Code reviews the result.

The new developer remembers nothing from the last chat. It reads only what
is written down in the repo. So all context, skills and task details live in
project files that every tool reads, never in one tool's chat history or
memory.

## What the tools support

- **Skills:** opencode reads `~/.claude/skills`, where `install.sh` links
  `claude/skills/`. Claude Code and opencode already share one set of skills.
  [opencode skills docs](https://opencode.ai/docs/skills)
- **Project instructions:** opencode reads `AGENTS.md`, and falls back to
  `CLAUDE.md` when there isn't one. Claude Code reads only `CLAUDE.md`. Its
  docs recommend a `CLAUDE.md` that contains `@AGENTS.md`, so both tools read
  the same file.
  [Claude Code memory docs](https://code.claude.com/docs/en/memory)
- **A model for each role:** `opencode.json` can give each agent its own
  model, for example a strong `plan` agent and a cheap `build` agent. The v1
  docs use the `agent` key and the v2 docs use `agents`, so check the
  installed version.
  [opencode agents docs](https://opencode.ai/docs/agents/)
- **Claude Code on a local model:** Ollama v0.14 and later serve the
  Anthropic Messages API. Set `ANTHROPIC_BASE_URL=http://localhost:11434` and
  `ANTHROPIC_AUTH_TOKEN=ollama`, then run `claude --model <model>`. Raise
  `OLLAMA_CONTEXT_LENGTH` first.
  [Ollama docs](https://docs.ollama.com/api/anthropic-compatibility)
- **Emacs:** `doom/config.el` already runs opencode in agent-shell, which
  talks to agents over the Agent Client Protocol (ACP). The same package can
  also drive Claude Code, Codex and Gemini.
  [agent-shell](https://github.com/xenodium/agent-shell)

## Three layers of context

### 1. Project knowledge: `AGENTS.md` in each repo

- It holds build and test commands, a short architecture overview,
  conventions, things to avoid, and whether the project is confidential.
- `CLAUDE.md` becomes one line, `@AGENTS.md`, plus any notes only Claude
  needs.
- Claude's memory files under `~/.claude` are visible only to Claude. Move
  lasting project facts into `AGENTS.md`.

### 2. Skills: `claude/skills/` in this repo

- Write skills so any tool can follow them. Avoid steps that need features
  only Claude Code has, such as subagents.
- Add two skills:
  - `write-plan`, for the planner: writes the plan file in the format below.
    Reuse the rules in `claude/skills/implement/references/author-brief.md`.
  - `execute-plan-step`, for the executor: do one step, run its checks,
    commit, add a note to the handoff log, then stop. Keep it short and
    strict: cheap models follow long skills poorly.

### 3. The task: a plan file in the repo

Path: `.agents/plans/<task>.md`.

```markdown
# Goal
# Done when
## Step 1: <title>   status: todo | done | blocked
- Files to change; helpers, interfaces and test fakes to reuse
- Exact check commands (build, test, lint)
- Out of scope
## Handoff log
<!-- The executor adds: what changed, check results, what failed, open questions -->
```

Every step must make sense on its own. The local models have 32k of context
(the limit in `opencode/opencode.json`), too little to read a long
conversation. Each step names its files, the helpers to reuse and its checks.

## Workflow

```
Claude Code (planner) → plan file → cheaper model (executor) → Claude Code (reviewer)
SPC o c, plan mode      in repo      agent-shell + opencode      two-axis-review on the diff
```

1. **Plan:** in Claude Code, ask for a plan. The `write-plan` skill writes
   the plan file. Commit it.
2. **Execute:** start a new opencode session for one step. It reads
   `AGENTS.md`, the plan file and the skill, nothing else.
3. **Review:** Claude Code runs `two-axis-review` on the branch, with that
   step as the spec.
4. **Fix:** findings go into the handoff log. A new executor session reads
   them and fixes them, so nothing depends on chat history.
5. Repeat for the next step.

## Doom Emacs commands

- `SPC o c`: the existing Claude Code menu, for planning and review.
- `SPC o h` (new): hand off a step.
  1. Pick a plan file in the current project.
  2. Take the first step marked `todo`.
  3. Open an agent-shell opencode session at the project root and send:
     "Load the `execute-plan-step` skill. Plan: `<path>`. Do step N."
- `SPC o r` (new): send the Claude Code session a request to run
  `two-axis-review` on the branch against the base branch, with that step as
  the spec.
- `SPC o m` (new): pick the executor's model (local Ollama, OpenRouter or a
  cheap cloud model) for one session. A per-project `opencode.json` sets the
  default.
- A command that adds `AGENTS.md`, a one-line `CLAUDE.md` and
  `.agents/plans/` to a new project.

## Choosing models

| Role | Model | Why |
|---|---|---|
| Plan and review | Claude Code (Opus) | Needs judgment; runs once per task |
| Execute small, clear steps | Local Ollama (free, private) | Fine when the step names its files and checks |
| Execute bigger steps | A cheap cloud model through OpenRouter | Local models with 32k of context struggle with multi-file work |

Confidential projects: the `implement` skill's local mode already forbids
cloud tools. Executor sessions there use only Ollama. `SPC o h` checks the
confidentiality line in `AGENTS.md` before it starts a cloud model.

## Limits

- The quality of the whole setup depends on the plan. Vague steps use up the
  savings in fix rounds.
- agent-shell's opencode support is newer than its Claude Code support. Test
  one full handoff loop before building the rest.

## Build order

1. `AGENTS.md` and a one-line `CLAUDE.md` in one real project.
2. The `write-plan` and `execute-plan-step` skills.
3. The `SPC o h` hand-off command.
4. The `SPC o r` review command and the `SPC o m` model picker.
