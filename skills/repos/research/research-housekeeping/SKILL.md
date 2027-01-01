---
name: research-housekeeping
description: Tidy the research/ tree of the research viewer repository — re-tag domains from all of their files, rename a domain's folder or display name, merge overlapping domains, split a domain, and rename or merge tags — by proposing changes for approval and applying them with dev/research-admin. Use when the user says "調査テーマを整理して", "ドメインを整理して", "タグを付け直して", "タグを見直して", "このドメインを統合して", "ドメインを分けて", "ドメイン名を変えて", "表示名を変えて", "housekeeping", "tidy the research domains", or after new research runs were added and tags may be stale. Runs only when the user invokes it; it never schedules itself.
---

# research-housekeeping — Tagging and tidying research themes

A skill that reviews the research themes (domains) in `research/`. The work is divided as follows: **Claude decides, `dev/research-admin` executes, the user approves**. The source of truth for the specification is the 「整理」 section of `research/README.md`.

Write the proposals, questions and reports for the user in Japanese.

## Terms

| Term | Meaning |
|---|---|
| Domain | `research/runs/<name>/` and `research/domains/<name>/`. The folder name is the domain name |
| Tag | A keyword attached to a domain. Write the `id` from `research/_meta/tags.yaml` in `tags` of `domains/<name>/domain.yaml` |
| Housekeeping operation | Re-tagging / renaming or merging tag ids / changing a display name / renaming, merging or splitting a domain |

## Rules

- Do not move or rename files by hand. Do not use `git mv` either. Always go through `dev/research-admin` (it updates the link rewrites, the redirect table, the change records and `latest` together).
- Apply (`--apply`) only the operations the user approved. Before approval, show the effects with a dry-run (without `--apply`).
- Do not rewrite the contents of `runs/`. The only exception is the link rewriting that `dev/research-admin` does.
- Do not write `_meta/redirects.yaml` or `_meta/changes/` by hand. In `_meta/tags.yaml`, only adding new tags and correcting `label` / `aliases` / `description` may be done by hand, but use `dev/research-admin tags add` to add tags.

## Procedure

### 1. Decide the scope

Decide the targets from the user's instruction. Examples: 「タグだけ」 → step 3 only; 「ptcg 周り」 → only that domain and its merge candidates. If nothing is specified, do steps 2 to 5 for all domains.

### 2. Look at the current state

```bash
dev/research-admin check
dev/research-admin report          # for machine-readable output, use --json
```

- Fix the errors from `check` first (for a domain that has no `domain.yaml`, create it together with the tags in step 3).
- What to look at in `report`:
  - `[tags stale]`: no tags are set, or there is a run / study / discussion newer than `tags_reviewed` → target of step 3
  - `Overlap candidates`: pairs whose URLs collected by gather or whose tags overlap → merge candidates
  - `Tags`: tags attached to only 1 domain, tags attached to half or more of the domains → candidates for reviewing the tag dictionary

### 3. Decide the tags (per domain, from all of its files together)

For each target domain, read **the indexes of all phases and all dates, and the human-written layer of `domains/<d>/`** (studies / discussions / README.md). At minimum:

- `runs/<d>/clustering/*/index.md` (all dates)
- `runs/<d>/gather/*/*/` and `runs/<d>/retrieval/*/*/index.md`
- `domains/<d>/studies/*/index.md`, `domains/<d>/discussions/*.md`, `domains/<d>/README.md`

Then:

1. Choose the tags that apply from the existing tags in `research/_meta/tags.yaml` (use `aliases` as clues too).
2. Propose a new tag only for a concept that the existing tags do not cover. The id is `snake_case`; the `label` is a short Japanese or English name shown on the screen.
3. Aim for 3 to 6 tags per domain. Do not end up with mostly tags that are attached to only one particular domain (the purpose is to be able to look across domains).

### 4. Decide on structural changes

| Operation | Guideline for the decision |
|---|---|
| Merge | The domains investigate the same subject (the same competition, the same product, the same question) from different viewpoints. Many URLs overlap |
| Split | One domain contains runs or studies that are almost unrelated to each other |
| Rename | The folder name does not describe the contents. If changing only the display name is enough, use `title` |
| Rename or merge tag ids | There are synonymous tags, or the granularity is not consistent |

In a merge, make the merge destination the domain with the broader contents and the more existing links. Collisions, such as both the merge source and the merge destination having a `README.md` or having a study with the same name, are reported by the dry-run as conflicts, so propose how to resolve them as well.

### 5. Propose and get approval

Put the proposals into one table so that the user can approve or reject each operation (multiSelect of AskUserQuestion). Each row carries the following, written in Japanese as shown: 「操作 / 対象 / 理由 / dry-run で分かった影響」, where the last one covers the number of moves, the number of link rewrites, the conflicts, and the switch of latest shown by `relink latest: ... a -> b`. When latest switches to a run of the merge source, state this explicitly and confirm that it is acceptable.

Dry-run examples:

```bash
dev/research-admin tags add imperfect_info "不完全情報ゲーム"
dev/research-admin tags set kaggle_ptcg game_ai imperfect_info kaggle
dev/research-admin merge kaggle_ptcg_ai_battle --into kaggle_ptcg --reason "同一コンペ"
dev/research-admin split cate --to cate_metrics --paths runs/cate/retrieval/20260322 --title "uplift 評価指標"
dev/research-admin rename legal_tech legal_ai --reason "対象を明確化"
dev/research-admin title dataiku "Dataiku 活用事例"
dev/research-admin tags merge rl reinforcement_learning --into reinforcement_learning
```

### 6. Apply

Run only the approved operations, in order, by adding `--apply` to the same commands. The order is "additions to the tag dictionary → structural changes (merge / split / rename) → re-tagging (tags set)". A structural change removes `tags_reviewed` of the merge destination, so re-tag last.

- A failed operation is rolled back automatically (`not applied: ...`). Fix the reported problem and then run it again.
- After a structural change, `dev/sync-domain-links` runs automatically.

### 7. Check and report

```bash
dev/research-admin check
```

Confirm that there are 0 errors, and report what was changed (tags, moves, added redirects) and what was rejected or put on hold. Create a commit or a PR only when the user tells you to.
