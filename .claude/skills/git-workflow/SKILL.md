---
name: git-workflow
description: >-
    How a change moves through PowerUps' git: branch naming, Conventional Commit messages, pushing, opening and
    readying PRs, stacks and landing. The dev pipeline relies on it; use it before any commit, push or PR here.
---

# Git workflow

This is the dev plugin's `git-workflow` contract (start, checkpoint, publish, stack, land). `main` takes only pull
requests, squash-merged, so **the PR title becomes the commit on `main`**, and that commit **releases itself**:
`feat` a minor version, `fix`/`perf` a patch, `!` or a `BREAKING CHANGE:` footer a major one, other types nothing
(`docs/RELEASING.md`). Pick the type for what a user gets, not for the size of the diff.

- Format: `<type>(<scope>): <summary>` — Conventional Commits, English, imperative, lowercase summary, no trailing
  period. Types: `feat`, `fix`, `perf`, `refactor`, `docs`, `test`, `style`, `build`, `ci`, `chore`, `revert`.
- Scope: optional, the area touched (`mission-control`, `settings`, `cli`, `design`); omit it for repo-wide changes.
- No tracker: a change is not tied to an issue.

## Start

Every change is based on `main`, on a branch `<type>/<short-kebab-slug>`:
`git switch -c fix/tap-timeout origin/main`. Paseo worktrees are already on their own branch. A draft PR early is
optional.

## Checkpoint

Run the `verify` skill's scoped checks, then commit in the format above and push: `git push -u origin HEAD`.
Confirm the push landed: `git rev-parse HEAD` equals `git rev-parse @{u}`.

- **Only given files:** `git add -- <files>` with nothing else staged (check `git diff --cached --name-only`), then
  commit; repeat per group.
- **What is already committed:** `git push` (`git push -u origin HEAD` for a new branch).
- **nzyme submodule:** a change inside `nzyme/` lands first as a PR to `kedrzu/nzyme` (`nzyme/CLAUDE.md`); this repo
  then sets the gitlink to the merged commit on nzyme's `main` (`git -C nzyme checkout <sha> && git add nzyme`), in
  the task's own PR. Never commit a pin that is not on nzyme's `main`.

## Publish

`gh pr create --base <base> --title "<conventional title>" --body-file <file>`, or `gh pr ready` for a draft. The
body says what changed and why, in English, and for a change in `Features/` or `System/` whether the "Manual
verification" list in `README.md` was clicked through. CI (`Build`, `Swift`) must be green.

## Stack

GitHub's native stacked pull requests, through `gh api`. A node is an ordinary `<type>/<slug>` branch whose PR's base
is the node below, with its own Conventional Commit title; the bottom node's base is `main`.

- **Add a node:** with the current node committed and pushed, `git switch -c <type>/<slug>`, commit,
  `git push -u origin HEAD`, `gh pr create --draft --base <node below> --title … --body-file …`. Then join it to the
  stack — the first extra node creates it, later ones append:
  `echo '{"pull_requests":[<bottom>,<new>]}' | gh api -X POST repos/kedrzu/PowerUps/stacks --input -` or
  `echo '{"pull_requests":[<new>]}' | gh api -X POST repos/kedrzu/PowerUps/stacks/<stack>/add --input -`.
- **Read the chain:** `gh api "repos/kedrzu/PowerUps/stacks?pull_request=<any node>" --jq '.[0] | .number,
  (.pull_requests[] | "\(.number) \(.head.ref) \(.state)")'` prints the stack number, then the nodes bottom to top.
  The tip is the last open one; `git switch <head.ref>` checks out any node `k`.
- **Propagate an edit to a lower node:** commit and push it, then for each node above it, bottom-up:
  `git switch <node> && git merge <node below> && git push`. `origin/main` is merged into the bottom node only.
  Merge, never rebase or force-push.
- **GitHub rewrites the upper branches itself** after a partial merge; after `git fetch` take a rewritten node from
  the remote: `git switch -C <node> origin/<node>`.
- **Bottom node only:** a move of the `nzyme` gitlink.
- **Land the chain** (only on the owner's request):
  `echo '{"merge_method":"squash"}' | gh api -X PUT repos/kedrzu/PowerUps/pulls/<top>/merge-async --input -`, then
  poll `gh api repos/kedrzu/PowerUps/pulls/<top>/merge-async/<uuid> --jq .status` until it is not `pending`. Every
  node must be out of draft and green.

## Land

Only on the owner's request: `gh pr merge <n> --squash` (the title becomes the commit). A stacked PR lands through
`merge-async` (Stack).
