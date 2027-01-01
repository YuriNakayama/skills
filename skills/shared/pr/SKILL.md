---
name: pr
description: >
  Pull Request creation flow based on GitHub flow. Use whenever the user wants to
  open a PR, create a pull request, "PR を作って", merge feature work into main, or
  prepare changes for review. The skill walks through commit history checks, fills
  the repo's `.github/PULL_REQUEST_TEMPLATE.md`, picks an appropriate label, and
  runs `gh pr create --base main`. It does not handle release tagging — for that
  see the release-tag skill.
---

# PR Creation Flow (GitHub flow)

A skill for creating Pull Requests based on GitHub flow. `main` is the only long-lived branch and is always deployable; every change is merged as a PR into `main` from a short-lived feature / fix branch.

## Branch Strategy

```
feature/<topic>  → main   # new features and improvements
fix/<topic>      → main   # bug fixes and hotfixes (always fix, whether urgent or not)
```

Keep branch names short, using words from which the purpose can be read (e.g. `feature/data-export`, `fix/login-timeout`). Long-lived branches such as release / develop / hotfix do not exist. Releases are made by tagging `main` directly (see the `release-tag` skill).

## Steps

### 1. Check Commit History

To get the contents of the PR into your head, look at the commits made since this branch diverged from `main`.

```bash
git log --oneline main..HEAD
git log --graph --oneline main..HEAD
```

Also get a grasp of the diff:

```bash
git diff --stat main..HEAD
```

### 2. Verify Branch and Remote State

Confirm that the branch name is `feature/*` or `fix/*` and that the branch has been pushed to the remote. If it has not been pushed, push it first:

```bash
git branch --show-current
git push -u origin "$(git branch --show-current)"
```

### 3. Prepare the PR Body

Use the repository's template. Forcing skill-specific sections into the existing template breaks its format, so **copy it as it is and fill it in**:

```bash
cp .github/PULL_REQUEST_TEMPLATE.md tmp-pull-request-template.tmp
```

Open `tmp-pull-request-template.tmp` and fill in each section as follows (the section names are the Japanese headings of the template):

- **概要**: why this PR is needed, in 1 to 3 lines
- **変更内容**: a bulleted list of "the changes the reader should be aware of", not "the files that changed". Group by logical unit, not by commit
- **コメント**: supplementary notes such as points for the reviewer to watch, review viewpoints and follow-up work

### 4. Pick a Label

Attach a label to show the nature of the PR at a glance. Choose from the existing labels:

```bash
gh label list
```

When in doubt, use the following as a guide:
- Feature addition: `enhancement` / `feature`
- Bug fix: `bug` / `fix`
- Refactoring: `refactor`
- Documentation: `documentation`

If the repository does not have that label, omit `--label` (do not force it by creating one).

### 5. Create the Pull Request

Create the PR with `main` as the base. Make the title "one sentence from which the point of the change can be read on its own":

```bash
gh pr create \
  --base main \
  --head "$(git branch --show-current)" \
  --title "<short title from which the point of the change can be read>" \
  --body-file tmp-pull-request-template.tmp \
  --assignee @me \
  --label "<chosen label>"
```

For several labels, repeat `--label` several times.

### 6. Cleanup

```bash
rm tmp-pull-request-template.tmp
```

## PR Template (the repo's actual file)

The contents of `.github/PULL_REQUEST_TEMPLATE.md` are as follows. Do not define a separate template inside the skill; use this as it is:

```markdown
#### 概要

#### 変更内容

#### コメント
```

## Commit Message Format

The title is an emoji + a concise description. Add a body when needed.

```
:<emoji>: <description>

<optional body>
```

| Emoji | Code | Type |
|-------|------|------|
| ✨ | `:sparkles:` | feat |
| 🐛 | `:bug:` | fix |
| ♻️ | `:recycle:` | refactor |
| 📚 | `:books:` | docs |
| ✅ | `:white_check_mark:` | test |
| 🔧 | `:wrench:` | chore |
| ⚡ | `:zap:` | perf |
| 👷 | `:construction_worker:` | ci |
| 🔥 | `:fire:` | remove |
| 🎨 | `:art:` | style |

## Notes

- The merge method is **squash merge by default** (to keep the history of main linear). If the repository settings already make squash the default, follow them and do not go out of your way to override
- Keep PRs **small, 1 topic per PR**. If several concerns are mixed, it is better to separate the commits and cut them into 2 PRs
- Passing the CI-equivalent checks locally before review (the test scripts listed by `ls dev/`, e.g. `dev/test`, `dev/test-backend`, `dev/test-bot`) reduces round trips
- Merged feature / fix branches may be deleted on the GitHub side (`gh pr merge --delete-branch` or from the UI)

## Language

Write all output to the user, PR titles, PR bodies and commit messages in **Japanese** (repository convention).
