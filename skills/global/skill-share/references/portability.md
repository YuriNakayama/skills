# How to write a skill that can be distributed

Skills in `skills/shared/` and `skills/repos/` are copied into a repository and run in that repository's clones, worktrees and cloud sessions.
They can assume neither the layout of the machine that has the hub (`~/project/...`) nor the repository name.

`skills/global/` is the exception. It is referenced by symlink from `~/.claude/skills` and used only on this machine, so absolute paths are allowed there.

## Paths

### Repository root

The `echo` messages in the code blocks below are shown to the user, so they are in Japanese.

```bash
ROOT=$(git rev-parse --show-toplevel) || { echo "git リポジトリの中で実行する" >&2; exit 1; }   # the current working tree (worktree)
common=$(git rev-parse --path-format=absolute --git-common-dir) || exit 1
[ "$(basename "$common")" = .git ] || { echo "メインリポジトリを特定できない: $common" >&2; exit 1; }
MAIN=$(dirname "$common")                                                                        # the main repository (the same when run from a worktree)
[ "$(git -C "$MAIN" rev-parse --is-inside-work-tree 2>/dev/null)" = true ] || { echo "メインリポジトリに作業ツリーが無い: $MAIN" >&2; exit 1; }
```

- The `MAIN` expression holds for a normal repository and its linked worktrees (also when run from a subdirectory).
- Where it does not hold: inside a submodule (returns `.git/modules/...`), a bare repository + worktrees (returns the parent of the bare repository), a directory not under git (git errors). The checks above stop in these cases. A layout that places a bare repository under the name `.git` (`git clone --bare <url> repo/.git` + `repo/<worktree>`) passes the `basename` check but stops at the final working-tree check. There may be layouts that have not been verified, so when it stops, ask the user about the layout.
- `--path-format` needs git 2.31 or later.
- A skill that does not use worktrees needs only `ROOT`.

### Bundled files

If `.claude/skills/<name>/` is committed in the repository, it exists in every worktree. If it is excluded by `.gitignore` (`*-workspace/`, etc.), it exists only in the main repository. Search so that it works either way, and stop if it is not found:

```bash
SKILL_DIR=
for d in "$ROOT" "$MAIN"; do [ -d "$d/.claude/skills/<name>" ] && SKILL_DIR=$d/.claude/skills/<name> && break; done
[ -n "$SKILL_DIR" ] || { echo "スキルのファイルが見つからない: .claude/skills/<name>" >&2; exit 1; }
```

Inside a Python script, use `Path(__file__).resolve().parent` as the base.

### What to point at, and how

| What to point at | How to write it |
|---|---|
| A file in the working tree | `$ROOT/...` (or a relative path that assumes running at the root) |
| Something shared between worktrees (DVC cache, large data) | `$MAIN/...`. The sharing setting itself lives on the repository side (e.g. `cache.dir` in `.dvc/config.local`), and the skill reads it |
| A file bundled with the skill itself | `$SKILL_DIR` from "Bundled files" above |
| Where worktrees are placed | Do not write it. If needed, look it up with `git worktree list` |
| Tool settings under the home directory (`~/.aws`, `~/.claude/agents`, etc.) | May be written as `~/...` (things assumed to exist on every machine) |

A plain relative path (`.dvc/cache`) points at the worktree itself when run from a worktree, so it cannot be used for shared things. Use `$MAIN`.
When a script needs an absolute path, build it from `$MAIN` or `$ROOT` within the skill's steps:

```bash
python3 "$SKILL_DIR/scripts/pick.py" --replays-dir "$MAIN/data/lake/replays"
```

### What must not be written

What `uv run src/hub.py check-paths` reports as errors in `skills/shared/` and `skills/repos/`:
- Paths to where projects are kept: `~/project/...`, `$HOME/project/...`, `${HOME}/project/...`, `/Users/<name>/project/...`
- Paths that start with `/Users/<name>/...` or `/home/<name>/...`
- The above followed by a placeholder (`~/project/<repo>/...`) is also an error, because the leading part is concrete

What `uv run src/hub.py check-paths` does not detect but must not be written:
- Relative paths that point outside the repository, such as `../<another-repository>`
- Descriptions that assume a specific repository name ("Values that differ per repository" below)

## Values that differ per repository

AWS profiles, S3 buckets, project names, directory layouts, and so on.

1. **Read them from the repository's settings.** Places that already exist in that repository, such as `.dvc/config`, `pyproject.toml`, `package.json`, `CLAUDE.md`.
   Example: DVC remotes with `dvc remote list`, the profile with `dvc config --show-origin remote.<name>.profile`.
2. **If there is none, look it up at run time / ask the user.** Branch on an existence check, as in "if `backend/.venv/bin/dvc` exists, use it".
3. **Do not write the value in the skill.** Once written, the skill works in only one repository and can no longer be merged with other repositories' versions.

Do not write a specific repository name in descriptive text (the description, headings) either ("this repo", not "PTCG repo").

## Exceptions

- `*-workspace/` (skill-creator's evaluation records: the output under `iteration-*/`, `benchmark.json`) is not a skill and is not distributed, so `uv run src/hub.py check-paths` does not check it as distributed material either. It is the result of past runs, so it need not be rewritten.
- Placeholder notations (`<branch>`, `...`, `{repo}`, `$VAR`, `*`) are not subject to the existence check outside distributed material (`skills/global/`, etc.) (the directories before the placeholder are still verified).

## Check

```bash
cd ~/project/98_skills && uv run src/hub.py check-paths
```

An `abs` line is a violation of these rules. There are no exceptions (no allowlist). If there is even one violation, `export` distributes nothing (with `export --repo X`, it stops only when a skill distributed to X has a violation). Files that git ignores are also distributed, so they are checked too.
