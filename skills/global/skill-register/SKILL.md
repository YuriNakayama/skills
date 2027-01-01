---
name: skill-register
description: Bring a repository under the skills hub (~/project/98_skills) so it receives hub skills and its .claude/skills changes are caught at commit time — pick which shared skills fit the repo, run `uv run src/hub.py register`, triage the skills it already has, wire the pre-commit check into an existing hook framework (husky, pre-commit), distribute, and commit on the repo side. Use when the user says "このリポジトリをハブの管理下に入れて", "ハブに登録して", "このリポジトリにもスキルを配りたい", "register this repo", or when a repo is missing from skills/repos.json but should get hub skills. For distributing to or importing from an already registered repo, use skill-transfer; for merging or sharing variants found during triage, use skill-share.
---

# skill-register: bring a repository under management

`uv run src/hub.py register` does the mechanical part (registering in `skills/repos.json`, automatically adding existing skills that are identical to shared ones,
installing `.git/hooks/pre-commit` and `post-checkout`). This skill handles the decisions before and after it.

The user reads and writes Japanese: write questions, tables and reports for the user in Japanese. `register` prints its output in Japanese; the quoted Japanese below is that output.

| What this skill does | Handed to |
|---|---|
| Choose the shared skills to distribute | — |
| Run `register` | — |
| Sort out the triage of existing skills | Import goes to skill-transfer; merging, sharing and portability fixes go to skill-share |
| Wire pre-commit and post-checkout into an existing hook framework | — |
| Distribute, and commit on the repository side | Distribution is the same as step 3 of skill-transfer |

Proceed on the assumption that the user has already decided the repository may be registered (that development is ongoing, that it is not a copy of another repository).

## Steps

### 1. Examine the repository

```bash
cd <repo>
git rev-parse --show-toplevel; git branch --show-current; git status --short | head
ls -a .claude/skills 2>/dev/null
ls pyproject.toml package.json dvc.yaml Cargo.toml go.mod 2>/dev/null
ls -a .husky .pre-commit-config.yaml 2>/dev/null; git config --get core.hooksPath
```

- Use a short name that does not collide with the existing names in `skills/repos.json` (such as the directory name with its numeric prefix removed). Confirm it with the user.
- If the repository is not under git, no hooks are installed. Tell the user so and proceed.

### 2. Choose the shared skills to distribute

Build the candidates by matching the description of each `skills/shared/*/SKILL.md` against the repository's languages and layout.

```bash
cd ~/project/98_skills
for d in skills/shared/*/; do n=$(basename "$d"); printf '%s\t%s\n' "$n" "$(sed -n 's/^description: *//p' "$d/SKILL.md" | head -1 | cut -c1-120)"; done
jq -r '.repos | to_entries[] | "\(.key)\t\(.value.shared | join(","))"' skills/repos.json   # use what similar repositories chose as a reference
```

- Leave out skills whose language or tools do not fit (`typescript-lint`, `vercel-react-best-practices`, etc. for a Python-only repository).
- Leave out the ones you are unsure about and show them as candidates (they can be added to `skills/repos.json` later).
- Show the candidates to the user as a table with the categories 「配る / 外す / 迷う」 (distribute / leave out / unsure) and have them decide. Same-named skills already in the repository are handled in step 3, so they need not be decided here.

### 3. Register

```bash
cd ~/project/98_skills
uv run src/hub.py register <repo-name> <path> --shared <comma-separated>
```

Read the three sections of the output:
- **登録** (registration): the skills that went into shared automatically (those already in the repository and identical to the hub).
- **フック（pre-commit、post-checkout）** (hooks): done if both say 「作った」 (created), 「追記した」 (appended) or 「書き換えた」 (rewrote). If an appended one says 「exec か exit があり〜」 (there is an exec or exit…), read the existing hook and verify that the appended part gets executed. If it says 「設置しない。〜次を追記する」 (not installing… append the following), go to step 5.
- **既存スキルの振り分け** (triage of existing skills): step 4.

On failure (exit 2), fix the cause (double registration, a name not in `skills/shared`, etc.) and rerun.

### 4. Triage the existing skills

Handle the list that `register` printed, one by one.

| Output | Handling |
|---|---|
| `skills/shared/<n> と中身が違う` (content differs from `skills/shared/<n>`) | Hand it to skill-share (merge it and make it shared, or split it into a separate name. It cannot be own under the same name) |
| `skills/... と同名` (same name as a global skill or another repository's own skill) | Hand it to skill-share (merge / share it, or split it into a separate name) |
| `ハブに無い` (not in the hub) | Ask the user whether to make it own, then `uv run src/hub.py import <repo-name> <n>`. Before and after importing, verify with `uv run src/hub.py check-paths` that there are no absolute paths, and if there are, fix them following skill-share's portability.md |

For skills that are not adopted, ask the user whether to delete them from the repository or keep them (if kept, they keep appearing in `diff` and pre-commit as `unmanaged`).

### 5. Wire into an existing hook framework (when the output says it is not installing)

Add what `register` printed from `# >>> skills-hub >>>` through `# <<< skills-hub <<<` to that repository's framework.

| Framework | Where to add |
|---|---|
| husky (`core.hooksPath` points at `.husky`) | The end of `.husky/pre-commit` and `.husky/post-checkout` (add to each the one printed for it) |
| pre-commit (`.pre-commit-config.yaml`) | Add a `repo: local` hook under `repos:` and have `entry` run the printed `if` statement with `bash -c`. `files: ^\.claude/skills/`, `pass_filenames: false`, `always_run: false`. Add post-checkout the same way with `stages: [post-checkout]`, `always_run: true`, and also run `pre-commit install --hook-type post-checkout` (post-checkout's arguments are passed via `$PRE_COMMIT_CHECKOUT_TYPE` and the like, so adjust the printed `"$3"` to match) |
| Other | Add the printed lines where that framework's pre-commit and post-checkout will execute them |

These are files managed in the repository and affect other people's commits too (they are built to do nothing in an environment without the hub or uv, but the hub's path goes into the file).
Before adding, show the diff and confirm with the user. If the user does not want it in a team repository, propose placing it in `.git/hooks/pre-commit` (their own environment only) (in that case, verify that the framework uses `.git/hooks`).

### 6. Distribute and commit

```bash
cd ~/project/98_skills
uv run src/hub.py check-paths
uv run src/hub.py export --repo <repo-name>
uv run src/hub.py diff --repo <repo-name>        # drift: 0
uv run src/hub.py check-repo <repo-name> --path <path>   # exit 0
```

On the repository side, commit `.claude/skills`, `.hub-manifest`, and the hook configuration changed in step 5.
Confirm with the user which branch to commit to (on the default branch, cut a new branch. Do not mix it into an unrelated working branch).
For the hub-side changes too (`skills/repos.json`, imported skills), commit only when the user tells you to.

## What to report

- The registered name, path, and the shared skills to distribute (including those added automatically).
- Where pre-commit was installed (or why it was not installed).
- The result of triaging the existing skills (what was imported, what was handed to skill-share, what was kept).
- The results of `diff` and `check-repo`, and the branch committed to (or that nothing was committed).
