# Repository workflow

This is a personal dotfiles repository. Routine changes do not need pull requests.

- Work on the current branch, normally `main`.
- Do not create or switch branches, create worktrees, or open pull requests unless the user explicitly requests that workflow.
- Before integrating remote changes, fetch and compare the local and remote commits. Prefer fast-forward-only pulls, preserve local work, and report when everything is already synchronized.
- Commit and publish changes only when requested. Run the relevant checks before committing.
- Respect higher-priority workspace rules for publishing. If those rules require the owner to push to `main` or `master`, leave the changes ready locally and provide the exact push command. Do not introduce a feature branch or pull request as a workaround.
