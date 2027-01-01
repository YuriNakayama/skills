---
name: skill-transfer
description: Move skills between the skills hub (~/project/98_skills) and each repo's .claude/skills (any worktree or branch) — export (distribute) hub changes to repos with `uv run src/hub.py export`, check differences with `diff`, and import skills that were edited or created inside a repo back into the hub, keeping each skill's shared/own classification. Use when the user says "スキルを配布して", "スキルをリポジトリに配って", "スキルを取り込んで", "リポジトリで直したスキルをハブに戻して", "ハブと同期", "sync skills", after editing a skill in the hub, or after a skill under some repo's .claude/skills was edited or created directly. Does NOT change whether a skill is shared across repos or repo-specific, does not merge variants, and does not rewrite skill contents for portability — hand those to the skill-share skill.
---

# skill-transfer: distribution (export) and import between the hub and repositories

The hub `~/project/98_skills` is the source of truth for skills, and each repository's `.claude/skills` is a copy of it.
This skill only determines "which side is newer" and carries skills across; it makes no judgment about a skill's contents or classification.

The user reads and writes Japanese: write questions and reports for the user in Japanese.

| What it does | What it does not do (hand to skill-share) |
|---|---|
| Distribute hub changes to repositories | Changing the shared ⇄ own classification (sharing, splitting into a separate name), stopping distribution |
| Import changes and new skills made in a repository into the hub, keeping the current classification | Merging variants with each other |
| Show conflicts (both / unknown) and have the user choose | Fixing portability problems such as absolute paths, resolving duplicates (`check-duplicates`) |

## Layout (background knowledge)

| Hub | Destination | Method | What is covered |
|---|---|---|---|
| `skills/global/<name>` | `~/.claude/skills/<name>` | Symlink | Everything |
| `skills/shared/<name>` | `<repo>/.claude/skills/<name>` | Copy | Those listed under `shared` in `repos.json` |
| `skills/repos/<repo>/<name>` | `<repo>/.claude/skills/<name>` | Copy | Those listed under `own` in `repos.json` |

- The configuration is `skills/repos.json`. `path` is relative to the hub root, not to the file's location (`skills/`) (`~` cannot be used).
- Each repository's `.claude/skills/.hub-manifest` holds the hash of each skill at the last distribution, and the state is decided by a three-way comparison of hub, repository and hash.
- `src/transfer.py` does not delete from the destination a skill that was removed from `repos.json`.
- `~/.claude/skills/synced` and `learned` are managed by the Claude app, so do not touch them.

## Steps

### 1. Look at the state

```bash
cd ~/project/98_skills
uv run src/hub.py diff          # for one repository only, --repo <repo>
uv run src/hub.py check-paths
```

`diff` lists only the skills that differ (a skill that is not listed is `same`).

If either `uv run src/hub.py check-paths` or `uv run src/hub.py check-duplicates` exits 1, do not distribute (`export` also runs both itself before distributing and distributes nothing if one fails). Confirm the exit code from the command's exit code itself, not from the last line of output.
- `repos` / `symlink` / `link` lines: fix as reported (`repos.json`, broken links, etc.). If the fix would change the classification, hand it to skill-share.
- `abs` lines (a distributed skill has an absolute path): it must be fixed following skill-share's `references/portability.md`. Tell the user and hand it to skill-share.
- `check-duplicates` lines (same name with different content, same name across layers, etc.): it must be merged or split into a separate name. Hand it to skill-share.
- There are no exceptions (no allowlist). Do not distribute while violations remain.

Exit 2 means the check itself failed (jq is missing, a temporary directory could not be created, etc.). Fix the cause and rerun.

### 2. Handle each state

| State | Meaning | Handling |
|---|---|---|
| `new` | Not in the repository yet | Distribute |
| `hub` | Only the hub changed | Distribute |
| `repo` | Only the repository changed | Import |
| `both` | Both changed | Show the `diff -r` of the hub version and the repository version and have the user choose which to keep. Do not merge on your own |
| `unknown` | There is a difference and no record | Same as `both` |
| `unmanaged` | Exists only in the repository | See "unmanaged" below |

**Import** keeps the current classification (omit `--to`). Bulk import with the name omitted (`import <repo>`) also imports every `unmanaged` skill as own, so when there are `unmanaged` skills, do not use it; specify the skill name.

```bash
uv run src/hub.py import <repo> <name>     # a shared skill goes to skills/shared/, an own skill to skills/repos/<repo>/
```

When omitted, the import source is the working tree at the registered location. Import a skill developed in a worktree or on a branch with one of the following:

| Location | Option |
|---|---|
| The worktree / working tree you are in | `--here` (`uv run --project ~/project/98_skills ~/project/98_skills/src/hub.py import <repo> <name> --here`) |
| Another working tree | `--path <worktree>` (the notices from pre-commit and the hooks show it in this form) |
| A merged branch, or a branch that is not checked out | `--ref <branch>` (reads the committed content. Files that git ignores are not included) |

After importing, commit in 98_skills and then distribute with `uv run src/hub.py export --repo <repo>` (uncommitted skills are not distributed). It writes only to working trees that have the default branch checked out and skips other branches (work in progress). Deliver to another branch with `--path <worktree>`, after confirming with the user.

Importing a shared skill means it is distributed to every repository that uses it at the next distribution. Before importing, show the affected repositories:

```bash
jq -r --arg n <name> '.repos | to_entries[] | select(.value.shared | index($n)) | .key' skills/repos.json
```

If the user says they want the change for this repository only (e.g. "このリポジトリだけの変更にしたい"), that is un-sharing, so hand it to skill-share. Do not add `--to` (changing the classification is skill-share's job).

For **both / unknown**, once the user has chosen:
- Keep the repository version: `uv run src/hub.py import <repo> <name> --force`.
- Keep the hub version: overwrite with a distribution using `--force`. This is a distribution, so do it in step 3 (finish the imports first, and make `uv run src/hub.py check-paths` pass before it). `--force` overwrites every `repo` / `both` / `unknown` skill in that repository, so if there are others, import them first or confirm with the user that the hub version is fine.

When skill-share hands over with "keep the hub version for `unknown`" (a repository where an unmanaged version was shared), the user's decision is already made, so keep the hub version. Do not `import`.

For **unmanaged**, check in order from the top.

```bash
cd ~/project/98_skills
{ find skills/shared -mindepth 1 -maxdepth 1 -type d -name '<name>'; find skills/repos -mindepth 2 -maxdepth 2 -type d -name '<name>'; }   # same name in the hub (do not use globs; they stop in zsh)
git log --oneline -- 'skills/shared/<name>/*' 'skills/repos/*/<name>/*' 'shared/<name>/*' 'repos/*/<name>/*' | head -3   # history in the hub (the last two are the layout before the move into skills/. Quote them and pass them to git)
```

1. **Leftover of a skill whose distribution was stopped**: identical under `diff -r` to one of the same-named skills in the hub, or there is no same name but the hub has history. Do not import it; hand it to "Stop distributing" in skill-share (delete the copy or keep it).
2. **Variant of an existing skill**: the hub has the same name and the content differs. Hand it to skill-share (importing it as `own` adds one more variant).
3. **New skill**: the hub has neither the same name nor history. Ask the user whether to import it, and if so `uv run src/hub.py import <repo> <name>` (it becomes own for that repository).

After importing, show `git -C ~/project/98_skills diff`.

### 3. Distribute

An import may have changed the hub, so right before every distribution (including ones with `--force`) run `uv run src/hub.py check-paths` and confirm exit 0 (if an imported skill contains an absolute path, stop here and hand it to skill-share).

```bash
uv run src/hub.py check-paths
uv run src/hub.py export                         # or --repo <repo>
uv run src/hub.py export --repo <repo> --force   # only for repositories where keeping the hub version was decided for both / unknown
uv run src/hub.py diff                 # confirm drift: 0
```

If the only remaining drift is `unmanaged` skills the user decided to keep (such as copies of skills whose distribution was stopped), report that and finish.

### 4. Report

- The skills distributed and imported, and `git -C <repo> status --short -- .claude/skills` for each repository.
- If `.hub-manifest` is untracked, have the user decide whether to commit it in that repository.
- Tell the user that a repository not under git (one without `.git`) cannot be verified or restored from a diff.
- Tell the user that distributed files excluded by `.gitignore` do not show up in git (`*-workspace/` is not distributed).

Commit only when the user tells you to, in the hub and in each repository alike.

## Bringing a repository under management / a commit was blocked

- If the user wants to distribute skills to a new repository (one not in `skills/repos.json`), hand it to skill-register.
- pre-commit blocks only on the default branch (main, etc.). On other branches it only notifies, so continue development as is and import with `--here` before the merge or with `--ref main` after the merge.
- If the user says a commit of `.claude/skills` in a registered repository was blocked by pre-commit, or a Claude Code hook tells you
  "skills hub: このリポジトリの .claude/skills に、ハブへ取り込まれていない変更がある" (the hook prints this message in Japanese), handle it from step 1
  (`uv run src/hub.py check-repo <repo> --path <worktree>` prints the same list).

## What not to do

- Edit `.claude/skills` on the repository side directly (fixes go in the hub. If you already fixed it in the repository, import it).
- Use `--force` before the user has decided which to keep.
- Add `--to` to `import`, or rewrite `shared` / `own` in `repos.json` (changing the classification is skill-share's job).
- Rewrite the checks in `src/` to make the checks pass.
