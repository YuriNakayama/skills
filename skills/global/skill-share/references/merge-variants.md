# Merging variants

When a skill of the same name exists more than once across `skills/shared/` and `skills/repos/<repo>/`, divide the differences into three kinds and handle each.

## 1. Sort out the versions

```bash
cd ~/project/98_skills
{ find skills/shared -mindepth 1 -maxdepth 1 -type d -name '<name>'; find skills/repos -mindepth 2 -maxdepth 2 -type d -name '<name>'; } | while read -r d; do
  echo "$(cd "$d" && find . -type f ! -name .DS_Store ! -path '*/__pycache__/*' -exec shasum {} + | sort -k2 | shasum | cut -c1-8)  $d"
done
# to also compare an unmanaged version that exists only in a repository, add <repo>/.claude/skills/<name> with the same expression
```

Treat versions with the same hash as one (e.g. ptcg and carrier are identical). See each version's last update with `git log -1 --format=%ci -- <dir>`.

## 2. Classify the differences

Compare representative versions with `diff -ru` and classify each hunk of the diff.

| Class | How to recognize it | Handling |
|---|---|---|
| (a) Environment-dependent values | Absolute paths, repository names, AWS profiles, bucket names, directory names, paths of the commands used | Compute them at run time using the method in `portability.md`, or read them from the repository's settings. Do not write the values in the merged version |
| (b) Real differences in behavior | The steps, options or decision criteria differ. A feature only that repository has (e.g. do not offer `repro` in a repository without dvc.yaml) | If it can branch on an existence check, put it in the merged version as a condition. If the branch is large or changes often, split it into a separate name (do not leave it as own under the same name) |
| (c) Simply outdated | One is an older version of the other. A typo fix, an addition, or a rule added later is missing on one side | Bring it up to the newer side. Judge which is newer from the update time and the content, and ask the user when unsure |

When unsure between (b) and (c) (a step that exists on one side only), check whether that step is meaningful in the other repository too. If it is, (c); if not, (b).

## 3. Show the user

Show a table in the following form and have the user decide the handling of (b) and any (c) you were unsure about. Write the table in Japanese, with these headers, as in this example:

| 箇所 | 版ごとの内容 | 分類 | 提案 |
|---|---|---|---|
| キャッシュの場所 | ptcg: `/Users/.../ptcg/.dvc/cache` / reinforce: `/Users/.../05_reinforce/.dvc/cache` | a | `$MAIN/.dvc/cache` |
| `dvc repro` の選択肢 | kaggriculture: あり / reinforce: なし | b | `dvc.yaml` があるときだけ出す |

## 4. Merge into one, or split into a separate name

- All differences are (a) and (c) → make every repository shared.
- (b) can be written as a conditional branch → make it shared. The branching condition must be something that can be determined from the repository's contents (whether a file exists, etc.); do not branch on the repository name.
- (b) cannot be written as a conditional branch → split the version whose behavior differs into a separate name ("Split into a separately named skill" in skill-share). Apply the (a) fixes to the split-off version too. Leaving it as own under the same name makes `check-duplicates` fail.
