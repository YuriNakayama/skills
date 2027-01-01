---
name: skill-share
description: Decide and carry out how a skill in the skills hub (~/project/98_skills) is classified — shared across repos (skills/shared/), repo-specific (skills/repos/<repo>/), or no longer distributed — and make skills portable enough to be distributed: merging diverged per-repo variants into one shared version, splitting a skill whose behavior must differ into a separately named skill, and removing absolute paths and other machine- or repo-specific values. Use when the user says "このスキルを共通化して", "shared にまとめて", "改変版を統合して", "このリポジトリだけ別の版にしたい", "共通化を解除", "shared から外して", "このスキルを配布しないで", "スキルの絶対パスを直して", "どこでも動くようにして", when uv run src/hub.py check-paths reports `abs` errors, or when uv run src/hub.py check-duplicates reports duplicated skills. For plain distribute/import that keeps the classification, use skill-transfer instead.
---

# skill-share: sharing, splitting into a separately named skill, and portability

A skill distributed from the hub must work as is in any clone, worktree or cloud session, and after folders are reorganized.
This skill decides "how to write a skill so it works anywhere" and "which repositories get the same version".
Hand the distribution itself to skill-transfer.

The user reads and writes Japanese: write questions, tables and reports for the user in Japanese.

- The portability rules are in `references/portability.md` (they apply to both `skills/shared/` and `skills/repos/`, because `own` skills are also distributed by copying).
- The criteria for merging variants are in `references/merge-variants.md`.

## Rules (no exceptions)

| Rule | What enforces it | How to fix a violation |
|---|---|---|
| Do not write absolute paths in distributed skills (`skills/shared/`, `skills/repos/`) | `uv run src/hub.py check-paths` | Compute the value at run time, as `references/portability.md` describes |
| One name has one content. Do not create the same name across layers, or the same name with different content | `uv run src/hub.py check-duplicates` | Move per-environment values out of the skill and merge. Split differences in behavior into a separate name ("Split into a separately named skill" below) |

Do not keep exceptions in an allowlist. If a skill cannot be fixed or split, do not distribute it ("Stop distributing").
`uv run src/hub.py export` runs both checks before distributing and distributes nothing if either fails.
`<skill-name>-workspace/` (skill-creator's evaluation records) is not a skill, so it is neither distributed nor checked (it is outside the rules, not an exception to them).

See the state (`same` / `hub` / `repo` / `both` / `unknown`) with `uv run src/hub.py diff --repo <repo>`. A skill that is not listed is `same`.

## Sharing (own variants → one shared version)

1. **Meet the precondition.** In every repository that has the skill, the skill must be `same` (not listed) or `hub`. If any is `repo` / `both` / `unknown`, resolve it with skill-transfer first (otherwise the changes on the repository side are lost).
2. **Collect the variants.**
   ```bash
   cd ~/project/98_skills
   { find skills/shared -mindepth 1 -maxdepth 1 -type d -name '<name>'; find skills/repos -mindepth 2 -maxdepth 2 -type d -name '<name>'; }   # do not use globs (in zsh the whole command stops when nothing matches)
   jq -r --arg n <name> '.repos | to_entries[] | select((.value.shared + .value.own) | index($n)) | "\(.key)\t\(if (.value.shared | index($n)) then "shared" else "own" end)"' skills/repos.json
   ```
   For an unmanaged version that exists only in a repository (one that skill-transfer handed over as `unmanaged`), add `<repo>/.claude/skills/<name>` directly to the versions being compared. Decide how to handle it in step 3 ("Handling an unmanaged version" below).
   Compare the versions with `diff -r`. Treat identical versions as one.
3. **Classify the differences** (`references/merge-variants.md`): (a) environment-dependent values, (b) real differences in behavior, (c) simply outdated. Show the classification to the user as a table and have them decide how to handle (b) (put it in the merged version as a condition / split it into a separate name). Do not leave it as own under the same name (that breaks the rules).

   **Handling an unmanaged version** (it is not in `repos.json`, so the manifest has no record of it either):

   | Decision | Steps |
   |---|---|
   | Reflect it in the merged version and make that repository shared too | Add it to shared in step 5 (no need to remove it from own). Its state becomes `unknown`, not `hub` (step 7) |
   | Keep it separate because the behavior differs | Follow "Split into a separately named skill" and make it an own (or shared) skill under a new name. Do not import it under the same name (transfer.py refuses) |
   | Do not adopt it | Ask the user whether to delete `<repo>/.claude/skills/<name>` (this deletes files on the repository side). If it stays, it keeps appearing in `diff` as `unmanaged` |
4. **Write the merged version.** Write it directly in the hub at `skills/shared/<name>` (create it if new). Replace (a) using the patterns in `references/portability.md`, and bring (c) up to the newer side.
   If you are only sharing one version as is, `uv run src/hub.py import <repo> <name> --to shared` also works. But only when that skill is `same` (with `hub`, transfer.py refuses, so distribute with skill-transfer first). Do not use it for merging. If a `skills/shared/<name>` with different content already exists, transfer.py refuses (`--force` overwrites it, but that skips the merge).
5. **Move the classification.** For each repository being shared:
   ```bash
   jq -e --arg r <repo> --arg n <name> '.repos[$r] as $e | if $e == null then error("unknown repo") else . end | .repos[$r].own -= [$n] | .repos[$r].shared = ((.repos[$r].shared + [$n]) | unique)' skills/repos.json > skills/repos.json.tmp \
     && mv skills/repos.json.tmp skills/repos.json \
     && { [ ! -d skills/repos/<repo>/<name> ] || rm -r skills/repos/<repo>/<name>; } \
     || { rm -f skills/repos.json.tmp; echo "分類を移せなかった" >&2; }
   ```
6. **Check.** After moving the classification, run `uv run src/hub.py check-paths` and `uv run src/hub.py check-duplicates`; both must exit 0 (a `skills/repos/<repo>/<name>` you forgot to delete, inconsistencies in `repos.json`, and leftover variants also show up here). Confirm the exit code from the command's exit code itself, not from the last line of output.
7. **Show the impact and hand over the distribution.** With `uv run src/hub.py diff`, show which repositories will be overwritten and how many files. A repository moved from own becomes `hub`. A repository added to shared from an unmanaged version becomes `unknown` and is skipped by a normal distribution. The user already decided in step 3 that it may be overwritten with the merged version, so hand over to skill-transfer with the message "keep the hub version for `unknown` (`--repo <repo> --force`)". Do not use `import` here (the merged version would be overwritten with that repository's old version and distributed to every repository).

## Split into a separately named skill (when one name needs versions with different behavior)

Do not make one repository use a different version under the same name (the old "un-sharing"). It breaks the `check-duplicates` rule, and `transfer.py` refuses it too.
Example: if the steps differ between git flow and GitHub flow, give each its own name. Another: experiments proceed differently for game AI and for reinforcement learning, so they were split into `experiment*` and `rl-experiment*`.

1. **Confirm the reason.** Do this only when the behavior really differs. If only per-environment values (command names, paths, project names) differ, do not split; move the values out using the method in `portability.md` and merge. If the branching condition can be written in terms of the repository's contents (whether a file exists, etc.), it is better to put it in one version as a condition.
2. **Decide the new name.** Use a name that exists nowhere in the hub (`find skills -mindepth 2 -maxdepth 3 -type d -name '<new>'` is empty). The command name the user calls changes, so confirm the name with the user.
3. **Create the new skill.** Put the version being split off in `skills/repos/<repo>/<new>` if only one repository uses it, or in `skills/shared/<new>` if several do. Change every place inside it that refers to its own name (`name:` in the frontmatter, `/<name>` commands, `.claude/skills/<name>/...` paths, `skill_name` in evals, names of related skills) to the new name. Do not change the same spelling where it is not the skill name (directory names, ordinary nouns).
4. **Write which to use.** In both descriptions, write which one to use (if the other one remains).
5. **Move the classification.** In that repository's entry in `skills/repos.json`, replace the original name with the new name. If no repository uses the original version any more, either delete the original version or rename the remaining version back to the original name (with one version there is no need to tell them apart by name).
6. **Check.** `check-paths` and `check-duplicates` must both exit 0.
7. **Hand over the distribution.** After distribution, a copy under the original name remains on the repository side as `unmanaged`. Tell skill-transfer to delete it after confirming that it is identical to the version the hub was distributing (that it was not rewritten on the repository side).

## Stop distributing

1. In the target repository, the skill must be `same` or `hub` (if it is `repo` / `both` / `unknown`, ask the user whether to import or discard the changes on the repository side).
2. Remove it from `shared` / `own` in `repos.json`. If it is own, delete `skills/repos/<repo>/<name>`. For a `skills/shared/<name>` that nobody uses any more, ask the user whether to delete it.
3. `src/transfer.py` does not delete the copy at the destination, so ask the user whether `<repo>/.claude/skills/<name>` may be deleted, then delete it (this deletes files on the repository side). The next distribution also removes it from `.hub-manifest`. Recommend deleting it. If the copy stays:
   - From then on it is shown as `unmanaged`, and `uv run src/hub.py diff` always exits 1 (drift never reaches 0).
   - `uv run src/hub.py import <repo>` with the name omitted imports it as own.
   If it stays, tell the user these two points, and do not use bulk import in that repository.
4. Run `uv run src/hub.py check-paths`.
5. When removing the repository itself from management (deleting it from `skills/repos.json`), first remove the pre-commit with `uv run src/hub.py uninstall-hook <repo>` (after deleting it, use `--path <dir>`).

## When only fixing portability

For `abs` errors from `uv run src/hub.py check-paths`, or when the user asks to make a skill work anywhere (e.g. "どこでも動くように"). Without changing the classification, rewrite the skill in the hub following `references/portability.md`. If there are several versions, apply the same fix to all of them (it is a good occasion to merge, so propose sharing). After rewriting, make `uv run src/hub.py check-paths` pass, and hand the distribution to skill-transfer.

Make no exceptions. A violation that cannot be fixed right away is not allowed and kept in distribution; do not distribute that skill until it is fixed ("Stop distributing"). Do not rewrite the checks in `src/` to make the checks pass.

## What to report

- The list of versions, the table of classifications (a/b/c), and the handling the user decided.
- The changes to `repos.json` (which repositories became shared / own, where distribution was stopped).
- The repositories that will be overwritten by the next distribution.
- Commit only when the user tells you to.
