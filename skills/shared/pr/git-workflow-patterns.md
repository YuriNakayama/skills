---
name: Git Workflow
description: GitHub flow based PR creation and release management
version: 2.0.0
---

# Git Workflow

PR creation and release management based on GitHub flow. `main` is the only long-lived branch, and every change is merged into `main` as a PR from a short-lived topic branch.

## Commands

- `/pr` — PR creation flow (the base is always `main`)
- `/release-tag` — cut a release by putting a semver tag on any commit of `main`

## Branch Strategy

```
feature/<topic>  → main   # new features and improvements
fix/<topic>      → main   # bug fixes and hotfixes (fix whether urgent or not)
```

Keep branch names short, using words that can be guessed from the PR title.

## Release Strategy

There are no long-lived branches such as `develop` / `release/*`. When a release is needed, put a tag directly on any commit of `main` (normally HEAD). See the `release-tag` skill for details.

## Merge Style

- The default is **squash merge**. Keep the history of `main` linear, with 1 commit per PR
- Delete merged topic branches immediately (`gh pr merge --delete-branch` or the GitHub UI)

## Conventions

- Keep a PR small and limited to 1 topic. If several concerns are mixed, split it
- Before review, pass the CI-equivalent checks locally (the test scripts listed by `ls dev/`, e.g. `dev/test`, `dev/test-backend`)
- Commits, PR titles and PR bodies are all written in Japanese (repository convention)
