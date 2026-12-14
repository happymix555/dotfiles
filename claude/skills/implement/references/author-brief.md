# Author brief

Include all of this in the author's instructions:

- The repository path or worktree path, the branch, and the base branch.
- The mode. In local mode, repeat the full list of things local mode forbids.
- The full text of the plan step, not just a link. Build only this step.
- The interfaces, helpers, and test fakes already in the repository that this step should reuse.
- Load the `engineering-rules` skill and run its checks before finishing.
- Commit to the branch in small commits that match the style in `git log`. Do not push, open a pull request, or merge. The main session does that.
- Report back: what changed, any new interface, lines added and removed, and the result of every check. Say plainly what failed or was skipped.
