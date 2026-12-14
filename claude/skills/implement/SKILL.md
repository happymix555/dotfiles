---
name: implement
description: Build one step of a plan on its own branch with an author subagent, then review and fix it with separate reviewer subagents until no real problem is left. Ends in a pull request on GitHub, or a local branch when the repository has no GitHub remote. Use only when the user asks for this workflow, for example "implement the next step of the plan", "do the next PR", or "build this with a review loop". Not for ordinary edits.
---

# Implement one plan step

The result is one reviewed branch. The user merges it. Never merge unless the user tells you to.

## 1. Pick the mode

Run `git remote -v`.

- **GitHub mode:** a remote points to github.com. The plan is usually an issue, and the result is a pull request.
- **Local mode:** anything else. Treat the project as confidential. Do not push, add a remote, run `gh`, publish a page or document, or put project names, code, or data in a web search. The plan is a file in the repository or text from the user, and the result is a local branch.

If you cannot tell which mode applies, use local mode.

## 2. Collect the inputs

- The plan and the step to build. If the user did not name a step, take the first unfinished one and say which it is. If there is no plan, ask for one or two sentences on what "done" means.
- The base branch. Use the default branch unless the user names another.
- Whether the previous step is merged into the base. If this step needs it and it is not merged, tell the user and stop.

Create a branch from the base. If the working tree has uncommitted changes, leave them alone: do not stash or commit them. Work in a new `git worktree` next to the repository instead.

## 3. Start the author

Start one subagent using the [author brief](references/author-brief.md). It has not seen this conversation, so put every fact it needs in its instructions.

## 4. Review

Load the `two-axis-review` skill and run it yourself, from this session. Do not hand it to a subagent, because subagents may be unable to start the two reviewers it needs. Give it the base branch as the fixed point and the plan step as the spec, so it asks the user nothing.

## 5. Fix and repeat

Sort the findings:

- **Must fix:** a broken documented standard, a missing or wrong requirement, or a real bug.
- **Optional:** code smells and matters of taste.

Check each must-fix finding against the code first, and drop the ones that are wrong. Send the rest to the author. Resume the same subagent if your tool allows it. Otherwise start a new one with the author brief, the branch, and the findings.

Review again after each fix, and tell the reviewers what the previous round found. Stop when no must-fix finding is left. If the third review still has one, stop and show the user what is left.

## 6. Hand over

In GitHub mode, look through the full diff for secrets, customer names, and private data before the first push. If you find any, stop and ask. Then push the branch and open the pull request. Load the `technical-writing` skill for its description.

Send the user one message with:

- The pull request link, or in local mode the branch name and the `git merge` command.
- What the change does, in one or two sentences.
- The checks that ran and their results, including any that failed or were skipped.
- Findings you rejected and why, optional findings, and open decisions.
- The next plan step.

If the diff touches more than about five files, offer the `human-review` skill.
