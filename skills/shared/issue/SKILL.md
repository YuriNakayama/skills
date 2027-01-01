---
name: issue
description: >
  Create GitHub issues from a short user request with `gh issue create`, written in
  Japanese and optimised for readability. Use whenever the user wants to file, open,
  raise or record an issue, ticket or TODO on GitHub — "issue にして", "issue を作って",
  "issue 立てて", "チケット化して", "後でやるので issue に残して", "バグとして登録して",
  "実験の issue を立てて" — even when they only name the problem in one line and never
  say "GitHub". Picks a template by kind (bug / enhancement / experiment), writes [TBD]
  for anything undecided instead of guessing, and creates the issue without a draft
  round-trip. Every issue links a file, committed to a feature/ branch, that shows the
  agreed result: an output image for experiments (problems, hypotheses, approach,
  conditions, logs, matplotlib figures, how to read the result) or a verification image
  for bugs and enhancements. Also use it to fill in the [TBD] items of an existing
  issue — "#12 の TBD を埋めて", "TBD を埋めたい", "未定だったところが決まった". Not for
  pull requests or for commenting on / closing issues.
---

# Issue Creation

Turn a short user request into a GitHub issue and create it right away with `gh issue create`.

**Readability comes first.** The reader (usually the user, later) should grasp in 10 seconds what the issue is about and what finishes it. That matters more than detail or completeness. When in doubt, choose the shorter, plainer wording.

**Write everything the user will read in Japanese:** the issue title and body, the verification image and output image, the labels inside figures, the PR title and body, commit messages, and your report. This file is in English; the Japanese text in it (section headings, table column names, fixed phrases, examples) is what you write, as is.

Two terms used throughout:

- **Verification image** (検証イメージ): for a bug or enhancement, a file that shows what you will see when you check the finished work.
- **Output image** (アウトプットイメージ): for an experiment, a file that shows what results the finished experiment should produce.

## Ground rules

- The request itself is the approval to create the issue. Do not show a draft and wait for confirmation (the user's preference). The approval also covers opening the PR for the verification image or output image (step 8). It does not cover merging that PR.
- Do not stop because something is undecided. Write `[TBD]` there, create the issue, and prefix the title with `[TBD] `. The items get filled in later with "Filling in TBDs" below.
- The target repository is the git remote of the working directory. If the user names another repository, create the issue there with `--repo owner/name`.
- Put no secrets in the body, the verification image or the output image: API keys, tokens, `.env` contents, S3 bucket names, AWS account IDs, personal email addresses. Blur them if needed (for example 「DVC バケット」).

## Steps

### 1. Check the repository and its labels

```bash
gh repo view --json nameWithOwner,visibility,defaultBranchRef
gh label list --limit 100
```

Use **only labels that already exist**. Do not create labels. Do not set an assignee.

### 2. Decide the kind

| Kind | When | Label |
|---|---|---|
| bug | It does not work, gives a wrong result, or crashes | `bug` |
| enhancement | New feature, improvement, refactoring, adding or fixing documentation | `enhancement` |
| experiment | Testing a hypothesis, comparing, measuring | `experiment` if it exists, otherwise `enhancement` |

Documentation fixes are also enhancements (do not use the `documentation` label). If no label fits, create the issue without one.

### 3. Decide whether to split

If the request holds several problems that can each be started and finished on their own, make one issue per problem. But if splitting cuts the context and makes them **harder to understand**, keep one issue and list the tasks as a checklist under 「やること」.

- Split: 「ログが出ない件と、README の誤字」 → unrelated, so two issues
- Keep together: 「blarglike のスコアが低い。plan が遅いのと敵を避けないのが原因っぽい」 → candidate causes of one problem, so one issue

### 4. Look for related issues

Make two or three keywords from the request and search, closed issues included.

```bash
gh issue list --state all --search "<keywords>" --limit 5
```

List clearly related issues as `#<number>` under 「関連」 at the end of the body. Leave unrelated hits out.

**If an open issue already plans nearly the same work, do not create a second issue beside it.** Two issues for one plan split the discussion and leave the reader unsure which one is current. Do not stop to ask either; pick one of these and go on:

- The existing issue can hold the request: add the request to it (rewrite its body and its linked image with `gh issue edit` and the contents API, as in "Filling in TBDs") and create nothing new.
- The request is wider than the existing issue: create the new issue, carry the existing issue's content over into it, and list the existing one under 「関連」.

Never close the existing issue yourself. In the report, say which issue was taken into which, and ask whether to close the one that is now covered.

### 5. Write the title and body

**Title**
- Japanese, 40 characters or fewer. A noun phrase or short sentence that tells what the issue is about on its own. Details go in the body.
- For a bug or an experiment, the title is **a short statement of the problem** (what is wrong now), not a name for the work. A title that names the work (「〜を足して確かめる」, 「〜を試す」) tells the reader what will be done but not why the issue exists.
- Good: `blarglike: 10 分でスコアが 4 しか取れない` / `RunPod 起動時に vCPU 下限を指定できない` / `actor の出力を待つ間、敵や障害物に反応できない`
- Bad: `修正` / `バグ` / `いろいろ改善` / `コントローラを足してスコアが上がるか確かめる`
- Count the characters after writing it (`python3 -c "print(len('<title>'))"`; letters, digits, symbols and spaces each count as one). If it is over 40, shorten it in this order: replace module names and paths with a short everyday name (`evaluate.report の HTML` → `レポート`) → move qualifiers such as 「run ごとの」 to the body → tighten particles. The limit keeps the title readable at a glance in the issue list.
  - Example: `evaluate.report の HTML に run ごとの LLM トークン数を出す` (45) → `レポートに LLM トークン数を出す` (19)
- If even one `[TBD]` remains in the body, the verification image or the output image, make the title `[TBD] <title>`, so that undecided issues stand out in the list. The 40-character limit applies to the part after `[TBD] `.

**Body**
- 「概要」 at the top is one or two sentences. Reading it alone must be enough to know what the issue is about.
- Bullets carry one fact per line and stay short. Avoid long paragraphs.
- Write every heading of the template except 「関連」.
- **Fill undecided or unknown points with `[TBD]`.** Do not guess. Add a few words saying what is undecided (for example `[TBD] 使う小さいモデル`). When the request does not state a policy (display format, threshold, deadline), `[TBD]` is better than deciding it yourself.
- Even for a short request, you may add facts that a quick look at the repository gives you (file paths, command names). Do not spend long investigating.
- Write 「やること」 and 「完了条件」 as checkboxes `- [ ]`, each phrased so that one can tell whether it is done.
- Put code, paths and commands in backticks.
- Write 「関連」 only when there is a related issue. Do not write 「なし」.

**Templates**

bug:
```markdown
## 概要
## 再現手順
## 期待する動作
## 実際の動作
## 完了条件
## 検証イメージ
[example.md](<URL on GitHub>)
## 関連
```

enhancement:
```markdown
## 概要
## 背景
## やること
## 完了条件
## 検証イメージ
[example.md](<URL on GitHub>)
## 関連
```

For a bug or enhancement, the verification image is where you agree, before work starts, on what will be seen once it is fixed or built (step 6).

experiment (the body holds only these three sections; the detailed shape of the result goes in the output image):
```markdown
## 概要
## 仮説
## アウトプットイメージ
[issue.md](<URL on GitHub>)
## 関連
```

「仮説」 in the body is the same numbered list as 「仮説」 in the output image, word for word.

### 6. Make the verification image or output image

For every kind, first give a concrete shape to **what should be visible when the work is finished**, put it in a file and link it. Use measured values where they exist and placeholder values elsewhere. This is agreed before work starts, and the work then aims at it.

| Kind | Name | Location |
|---|---|---|
| bug / enhancement | verification image（検証イメージ） | `docs/develop/evidence/issue/<label>_<issue number>_<name>/example.md` |
| experiment | output image（アウトプットイメージ） | `docs/plan/issue/<yyyymmdd>_<name>/issue.md`, with its figures in `figure/` in the same folder |

The two sections below say how to write each one. "Branch and commits" after them applies to both. Step 7 gives the order of work.

#### Verification image (bug / enhancement)

- Show concretely, with placeholder data, what you will see when you check the finished work. For example:
  - bug: the log or command output when the reproduction steps are run again, or the result of the tests that now pass
  - enhancement: a sample of the new screen, table or output (for a column added to a report, that table with placeholder values)
- Put before and after side by side when that shows the difference. If the spread of values is the point, add a chart (in a verification image a mermaid `xychart-beta` chart is enough; give it a `title` and axis names with units).
- Write `[TBD]` for anything undecided.
- Leave out details that can be settled at run time (number of seeds, run duration, environment) and disclaimers the reader does not need (「※ 数値はすべて仮」).
- In the location, `<label>` is the label you set (`bug` / `enhancement`), `<issue number>` is the number of the created issue, and `<name>` is a short name in lowercase letters, digits and hyphens (for example `enhancement_42_report-token-count`). The path needs the issue number, so write this file after creating the issue (step 7).

#### Output image (experiment)

The output image gives a shape, with measured values and placeholder data, to **what results the finished experiment should produce**. Its purpose is to agree, before any result is seen, on which problem is addressed, what the hypotheses are, what is changed, which logs feed which figures, and which outcome leads to which decision. The reader must be able to follow one line all the way through: this problem → this hypothesis → this change → this figure or table → this decision. Nothing in that chain may be left vague.

**Structure** (markdown; write these headings in this order. If one is missing, the reader cannot tell what the experiment checks)

| Heading | What to write |
|---|---|
| 用語 | A table of terms that only someone who knows the repository would understand, with their meanings. Leave the heading out if there are none |
| 課題 | What is happening now. At most 3 bullets |
| 仮説 | A numbered list, at most 5. What changes, and how which metric moves as a result. Use the same metric names as in 「検証に使うログ」 |
| アプローチ | A table with one row per change, columns: 工夫・中身・対応する課題と仮説・元にした根拠 |
| 条件 | A table of the conditions compared and what each one is. The baseline condition (今の設定) goes in the first row |
| 検証に使うログ | A table with one row per metric, columns: 指標・読むログ・計算・図表 |
| 結果 | Figures and tables, each with a number and a caption (「図 1」, 「表 1」) |
| 結果の読み方 | A table with columns: 仮説・見る結果・どうなったら・判断 |

- **課題:** Write only facts that hold now, each with its source when it is a measured value (for example the path of a result report). Leave out two things, because neither is a problem:
  - plans to measure (「まだ測っていない」, 「今の設定のログで先に測る」)
  - guesses (「〜の可能性がある」, 「〜と予想しているが、確かめていない」)

  Something you believe about the current state but have not measured is a hypothesis. Write it as the first hypothesis, about the baseline condition (「今の設定では、ゲーム時間の半分以上が actor の出力待ちである」), and give it a row in 「結果の読み方」 for the case where it turns out false.
- **課題 and 仮説 are short.** Each sentence carries what the reader needs to follow the experiment and nothing more. Background, mechanisms and the sources of ideas go in 「アプローチ」 or 「用語」.
- **仮説:** Every hypothesis must be checkable by a figure or table in 「結果」; if none shows it, add the figure or drop the hypothesis. Every hypothesis has at least one row in 「結果の読み方」.
- **アプローチ:** 「対応する課題と仮説」 names the problem the change addresses and the numbers of the hypotheses that test it (for example 「出力を待つ間に反応できない（仮説 2、4）」). 「元にした根拠」 is a paper, an earlier experiment, an issue and so on; write 「なし」 if there is none. Do not write where the code will change (file names, positions in the code): that is decided in the later task that implements the change, and designing the analysis does not need it.
- **検証に使うログ:** In 「読むログ」, go down to the file, the event type and the field name. Before writing a field name, confirm in the code or in an actual log that it exists. For a log that is not emitted yet, say 「新しく足す」 explicitly. Write `[TBD]` for anything you could not confirm.
- **Numbers in 結果:** For the baseline condition, use measured values when an existing result report or log has them. Use placeholder values only where nothing has been measured and for the conditions still to be tried. Numbers in tables and figures must agree.
- **結果の読み方:** 「仮説」 holds the number of the hypothesis that the row decides. Besides the criterion for adopting a condition, give rows for the cases where a hypothesis does not hold. For example: if the hypothesis about the baseline is false, the problem is small, so do not implement the change; if the metric moves but the score does not, conclude that the problem is not the main cause.
- **No contradiction between 課題, 仮説 and アプローチ.** Every change in 「アプローチ」 answers a problem in 「課題」 and is tested by a hypothesis; every hypothesis is about something that a condition actually does; one thing has one name everywhere in the file.
- **Every table row reads on its own.** A reader who looks at one row, without the rows above it or the text around it, must understand it. Do not write 「同じ」, 「上の行と同じ」 or 「上記」; repeat the words. Use the standard term where one exists instead of a phrase of your own, and define in 「用語」 any term the repository made up. If a `clarify` skill is available, apply it to the finished file.
- Write `[TBD]` for any undecided condition, metric or adoption criterion.

**Location:** `docs/plan/issue/<yyyymmdd>_<name>/issue.md`. Each issue has its own folder, which holds the output image and its figures and nothing else.
- `<yyyymmdd>` is the creation date. `<name>` is a short name in lowercase letters, digits and hyphens, taken from the title (for example `blarglike-plan-slow`). Do not use Japanese in it; it breaks GitHub URLs.
- Figures go in `docs/plan/issue/<yyyymmdd>_<name>/figure/<figure name>.png`.

**Figures**

Every comparison, distribution and trend gets a figure; tables are there to supply exact values. A figure shows at a glance the spread and the differences that an average hides. Draw a figure for every metric that appears in 「仮説」, including the final score.

- To compare conditions, **put them side by side in one figure, in the same form** (grouped bars, or lines in the same axes). Do not draw one figure per condition: the reader would have to go back and forth comparing axes.
- Distinguish conditions by both colour and pattern (hatch, line style). The baseline condition has the same colour (grey) in every figure. Each other condition also keeps its colour and pattern across figures.
- Every figure has a title, axis names with units, a legend, and a value label on every bar or point, so that it can be understood without the surrounding text.
- What to draw: grouped bars per bin for the spread of times or scores, grouped bars for comparisons across conditions or targets, lines for change over time.
- Draw PNGs with matplotlib (mermaid `xychart-beta` cannot draw grouped bars or a legend).
- **When the experiment runs over several targets (games, datasets, tasks), also show the breakdown per target.** An average over targets hides a target that moved the other way. Add a table with one row per target and condition and, where the values of single trials matter, one figure per target that holds all the conditions (one panel per condition with the same axis ranges, or all conditions in the same axes).
- If a `data-visualization` or `matplotlib` skill is available, follow it for everything these rules do not cover. These rules win where they differ (such skills may suggest labelling only some values, or a separate figure per condition).
- Embed each figure by relative path, with its number and caption above it.
  ```markdown
  **図 1　plan 1 回の所要時間の分布**

  ![plan 1 回の所要時間の分布](figure/fig_plan_time.png)
  ```

Build the drawing script from the template below and keep it in a temporary file (do not commit it). `matplotlib_fontja` is a package that bundles a Japanese font; importing it is enough to draw Japanese labels, whether or not the machine has a Japanese font installed.

```python
import sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib_fontja  # noqa: F401  importing it selects the bundled Japanese font
import numpy as np

bins = ["0〜5", "5〜10", "10〜15", "15〜20", "20〜25", "25 以上"]
series = [  # (condition, values, colour, hatch). The baseline comes first and is grey in every figure
    ("今の設定", [0, 1, 6, 18, 8, 2], "#808080", ""),
    ("入力を減らした設定", [30, 52, 7, 1, 0, 0], "#4C72B0", "//"),
]
x, w = np.arange(len(bins)), 0.8 / len(series)
fig, ax = plt.subplots(figsize=(9, 4.5))
for i, (name, vals, color, hatch) in enumerate(series):
    bars = ax.bar(x + (i - (len(series) - 1) / 2) * w, vals, w, label=name,
                  color=color, hatch=hatch, edgecolor="white")
    ax.bar_label(bars, fontsize=9)
ax.set_xticks(x, bins)
ax.set_xlabel("plan 1 回の所要時間（秒）")
ax.set_ylabel("回数（回）")
ax.set_title("plan 1 回の所要時間の分布")
ax.legend(title="条件", frameon=False)
ax.spines[["top", "right"]].set_visible(False)
fig.tight_layout()
fig.savefig(sys.argv[1], dpi=150)
```

Run it with the command below, which adds nothing to the repository's environment.

```bash
uv run --no-project --with matplotlib --with numpy --with matplotlib-fontja python <script> <output PNG>
```

If `uv` is not available, run the script with a Python that has matplotlib and, instead of `matplotlib_fontja`, set `plt.rcParams["font.family"]` to a Japanese font present in that environment (look in `matplotlib.font_manager.fontManager.ttflist`).

**Open every figure you drew and check it before committing.** Check that no character is garbled (□), that labels and the legend do not overlap, and that the numbers agree with the table. After a fix, open it and check again.

**Leave out** (not needed for the agreement, and they distract the reader)
- Details that can be settled at run time (number of seeds, run duration, GPU or environment, launch options). Do not write them as `[TBD]` either.
- Disclaimers the reader does not need (「※ 数値はすべて仮」, 「（仮）」 in headings).
- Notes under a table (such as a caution that a score is not the official one). Where a metric comes from belongs in 「検証に使うログ」.

#### Branch and commits (verification image and output image alike)

Create `feature/<name>` and commit there. The branch holds only the verification image or output image (and its figures), and a PR is opened from it once the issue exists (step 8). Implementation and running the experiment happen on a different branch from this PR, to keep creating an issue separate from working on it (the user's preference).
- When one request produces several issues, put all the files on **the same single branch** (named `feature/<name>` after what they have in common).
- If the user names a branch, add to it (do not create it if it exists).
- If no branch is named and the name you would create is taken, append `-2` or similar.

Commit through the GitHub API, without touching the local working tree.

```bash
default=$(gh repo view --json defaultBranchRef --jq .defaultBranchRef.name)
base=$(gh api "repos/{owner}/{repo}/git/ref/heads/$default" --jq .object.sha)
gh api "repos/{owner}/{repo}/git/refs" -f ref="refs/heads/feature/<name>" -f sha="$base"   # not needed when adding to an existing branch
gh api -X PUT "repos/{owner}/{repo}/contents/<path>" \
  -f message="docs: <name> の検証イメージ / アウトプットイメージ" \
  -f content="$(base64 < <local temp file> | tr -d '\n')" \
  -f branch="feature/<name>"
```

Figure PNGs are committed to the same branch with the same API. Their base64 can be too long for an argument, so have `gh` read it from a file.

```bash
base64 < <figure PNG> | tr -d '\n' > <temp file.b64>
gh api -X PUT "repos/{owner}/{repo}/contents/docs/plan/issue/<yyyymmdd>_<name>/figure/<figure name>.png" \
  -f message="docs: <name> のアウトプットイメージの図" \
  -F content=@<temp file.b64> \
  -f branch="feature/<name>"
```

After committing all the figures, list the file names on the branch and compare them one by one with the paths embedded in the output image. If a name differs by even one character, the figure does not show on GitHub.

```bash
gh api "repos/{owner}/{repo}/contents/docs/plan/issue/<yyyymmdd>_<name>/figure?ref=feature/<name>" --jq '.[].name'
```

The link to write in the issue is `https://github.com/<owner>/<repo>/blob/feature/<name>/<path>`.

### 7. Create the issue

Write the body to a temporary file and pass it with `--body-file` (do not embed the body in a shell string). Work in this order.

- experiment:
  1. Write the output image to a temporary file.
  2. Draw the figures, open them and check them. If the numbers disagree with the table, fix one or the other.
  3. Have the output image reviewed (below) and fix what the review finds. Redraw a figure if what it shows changed.
  4. Create the branch and commit the figures.
  5. Compare the committed figure file names with the paths embedded in the output image.
  6. Commit the output image.
  7. Create the issue with a body that links to it.

  **Review of the output image.** Whoever wrote a plan reads its gaps as filled, so the check is done by a reader who has only the file. If you can start a subagent, give it the output image and the figures, without your own explanation, and ask it to report each of these with the place and the reason:
  - contradictions between 「課題」, 「仮説」 and 「アプローチ」 (a change that answers no problem, a hypothesis about something no condition does, one thing under two names)
  - hypotheses that the figures and tables in 「結果」 would neither confirm nor refute, and hypotheses with no row in 「結果の読み方」
  - sentences in 「課題」 that are a plan to measure or a guess
  - table rows that cannot be understood without another row

  If you cannot start a subagent, reread the file yourself against the same four points. Fix every finding you agree with; do not ask the user about them.
- bug / enhancement (the verification image's path needs the issue number):
  1. Create the issue with nothing under 「検証イメージ」 and note its number.
  2. Create the branch and commit the verification image to `docs/develop/evidence/issue/<label>_<number>_<name>/example.md`.
  3. Put the link in the body and run `gh issue edit <number> --body-file <temp file>`.

```bash
gh issue create --title "<title>" --body-file <temp file> --label <label>
```

Omit `--label` when there is no label. When a request was split into several issues that relate to each other, list the earlier ones under 「関連」 of the one created later.

### 8. Open the PR

Open a PR from the verification image / output image branch into the default branch. Creating the issue is complete when this PR is merged; implementation and running the experiment are not part of it.

```bash
gh pr create --base "$default" --head "feature/<name>" \
  --title "docs: <shortened issue title> の検証イメージ / アウトプットイメージ" \
  --body-file <temp file>
```

- The PR body is two or three lines: which issue the files belong to, that there is no code change, and `Refs #<number>`. Do not write `Closes` or `Fixes` (merging would close the issue).
- When one request produced several issues, open a single PR and give one `Refs` per issue.
- Do not merge. The user merges.
- When the user says the PR has been merged, rewrite the link in the issue body to point at the default branch (`https://github.com/<owner>/<repo>/blob/<default branch>/<path>`) and run `gh issue edit <number> --body-file <temp file>`, so that the link survives deletion of the merged branch.

### 9. Report

Return the created issues as a table.

| # | タイトル | ラベル | URL |
|---|---|---|---|

Then one line each for:
- what was written as `[TBD]` (to be filled in later)
- the link to the verification image / output image, and the branch name
- the URL of the PR, that the user is the one to merge it, and that once they say it is merged you will rewrite the issue's link to point at the default branch
- that implementation and running the experiment happen on a different branch from this PR
- that an issue left with `[TBD]` can be completed later by asking 「#<番号> の TBD を埋めて」
- the existing issues listed as related; if an existing issue was taken into another (step 4), which into which, and the question whether to close the one now covered

## Filling in TBDs

When asked something like 「#12 の TBD を埋めて」 or 「未定だった閾値が 0.01 に決まった」, fill in the `[TBD]` items of the existing issue. Do not create a new issue.

1. **Find the issue.** If no number is given, search with `gh issue list --search "[TBD] in:title" --state open` and pick the one that matches the request. If several match and you cannot narrow it down, ask.
2. **Read it.** `gh issue view <number> --json title,body,labels`. Also read the linked verification image / output image with `gh api "repos/{owner}/{repo}/contents/<path>?ref=<branch>"` (note its `sha`).
3. **Collect the values.**
   - Use the values given in the request.
   - For what is missing, list the remaining `[TBD]` items and ask the user (use a question tool that offers choices if one is available, and add candidates found in the repository as recommendations). Ask at most four at a time.
   - Leave as `[TBD]` anything the user says is still undecided. Do not guess.
4. **Rewrite.** Replace `[TBD] <what was undecided>` with what was decided. Adjust the surrounding text only as far as the new value needs to read well. Do not change headings or structure. An output image in an older form or at an older location (a `<yyyymmdd>_<name>.md` file under a `plan/issue/` directory with its figures in `figures/<yyyymmdd>_<name>/`, a 「読み方」 heading, a 「変える場所」 column, no 「課題」 or 「検証に使うログ」 section, mermaid charts) is also left in its form and at its path unless the user asks to rebuild or move it: fill in only the `[TBD]` items.
5. **Fix the title.** Once no `[TBD]` is left in the body or the linked file, remove the leading `[TBD] ` from the title. If any remains, keep it.
6. **Apply.**
   ```bash
   gh issue edit <number> --title "<title>" --body-file <temp file>
   ```
   If the linked file changed, overwrite it on the same branch with a contents API PUT (add `-f sha=<the sha you noted>`).
   If the filled-in values change anything drawn in a figure (a condition name, numbers, an axis, a threshold line), redraw that figure and overwrite it at the same path. If nothing drawn changes, leave the figures alone. To redraw:
   1. Note the current figures and their `sha`: `gh api "repos/{owner}/{repo}/contents/<folder of the figures>?ref=<branch>" --jq '.[] | {name, sha, download_url}'`
   2. Fetch the current PNG (`gh api "repos/{owner}/{repo}/contents/<figure path>?ref=<branch>" -H "Accept: application/vnd.github.raw" > <temp file.png>`), open it, and note the chart type, each condition's colour and pattern, the axes and how values are labelled.
   3. Redraw in the same form, changing only what changed (the script that drew the figure was not kept, so build one from the template in step 6). Open the new figure and compare it with the original.
   4. Overwrite with `-f sha=<the sha you noted>`.

   If the link points at the default branch (the PR of step 8 has been merged), do not commit directly to the default branch: commit to a new `feature/<name>-tbd` branch and open a PR.
7. **Report.** Briefly: the items filled in (before → after), the `[TBD]` items that remain, and whether the title changed.

## Examples

The issue bodies and image files below are shown as they are written, in Japanese.

### enhancement

**Request:** 「blarglike で plan が 1 回 17 秒かかってて遅いので issue にして」

Title: `[TBD] blarglike: plan の呼び出しが 1 回 17 秒かかる` (a `[TBD]` remains under 「完了条件」)

Label: `enhancement`

```markdown
## 概要
blarglike で plan（計画立案）の LLM 呼び出しが平均 17 秒かかり、10 分で 35 回しか計画を更新できていない。

## 背景
- 計画の更新が遅く、状況の変化に追いつけていない可能性がある

## やること
- [ ] plan の入力トークン（平均約 3 万）を減らせるか調べる
- [ ] plan の呼び出し間隔と所要時間の関係を確認する

## 完了条件
- [ ] plan の所要時間が [TBD] 秒以下になる

## 検証イメージ
[example.md](https://github.com/<owner>/<repo>/blob/feature/blarglike-plan-speed/docs/develop/evidence/issue/enhancement_42_blarglike-plan-speed/example.md)
```

`docs/develop/evidence/issue/enhancement_42_blarglike-plan-speed/example.md`:

````markdown
# blarglike: plan の呼び出しを速くする — 検証イメージ

## 確かめ方
- blarglike を 10 分遊ばせ、plan 1 回の所要時間と回数を比べる

## 結果

| | plan 1 回の平均 | plan の回数 |
|---|---|---|
| 直す前 | 17 秒 | 35 回 |
| 直した後 | [TBD] 秒以下（例: 6 秒） | 90 回 |

```mermaid
xychart-beta
    title "直した後: plan 1 回の所要時間"
    x-axis "所要時間（秒）" ["0-5", "5-10", "10-15", "15-20", "20-"]
    y-axis "回数" 0 --> 60
    bar [30, 52, 7, 1, 0]
```
````

### experiment

**Request:** 「plan の入力を減らしたら blarglike のスコアが上がるか試したい。実験の issue 立てて」

Title: `[TBD] blarglike: plan の更新が 10 分で 35 回しかできない` (`[TBD]` items remain in the output image; the title states the problem, not 「plan の入力を減らして試す」)

Label: `enhancement` (when the repository has no `experiment` label)

```markdown
## 概要
blarglike で plan に渡す入力を減らし、計画の更新が速くなってスコアが上がるかを確かめる。

## 仮説
1. 今の設定では、計画が古いまま行動していた時間の割合が半分を超える。
2. plan の入力トークンを減らすと、plan 1 回の所要時間が短くなり、plan の回数が増える。
3. plan の回数が増えると、計画が古いまま行動していた時間の割合が下がる。
4. 計画が古いまま行動していた時間の割合が下がると、正規化スコアが上がる。

## アウトプットイメージ
[issue.md](https://github.com/<owner>/<repo>/blob/feature/blarglike-plan-slow/docs/plan/issue/20261220_blarglike-plan-slow/issue.md)
```

`docs/plan/issue/20261220_blarglike-plan-slow/issue.md` (its figures go in `docs/plan/issue/20261220_blarglike-plan-slow/figure/`):

````markdown
# blarglike: plan の更新が 10 分で 35 回しかできない — アウトプットイメージ

## 用語

| 用語 | 意味 |
|---|---|
| plan | エージェントが次の行動計画を LLM に出力させる呼び出し |
| 計画が古いまま行動していた時間 | 計画を作ってから 10 秒以上たった後に、その計画で行動していた秒数 |
| 正規化スコア | ゲームの得点を 0〜1 に直した値。`score.json` に出力される |

## 課題

- plan が 1 回平均 17 秒かかり、10 分で 35 回しか計画を更新できていない（`docs/report/20261215_blarglike.md` の実測値）。
- blarglike の正規化スコアは 0.003 である（`docs/report/20261215_blarglike.md` の実測値）。

## 仮説

1. 今の設定では、計画が古いまま行動していた時間の割合が半分を超える。
2. plan の入力トークンを減らすと、plan 1 回の所要時間が短くなり、plan の回数が増える。
3. plan の回数が増えると、計画が古いまま行動していた時間の割合が下がる。
4. 計画が古いまま行動していた時間の割合が下がると、正規化スコアが上がる。

## アプローチ

| 工夫 | 中身 | 対応する課題と仮説 | 元にした根拠 |
|---|---|---|---|
| plan の入力を減らす | [TBD] 減らし方（候補: 過去の観測を直近 5 件に絞る） | plan の更新が 10 分で 35 回しかできない（仮説 2、3、4） | なし |

## 条件

| 条件 | 内容 |
|---|---|
| 今の設定 | plan の入力は平均約 3 万トークン |
| 入力を減らした設定 | 今の設定の plan の入力を、アプローチの表の工夫で減らす |

## 検証に使うログ

ログは `data/output/<run_id>/events.jsonl`（1 行 1 イベント。`ev` がイベントの種類）。

| 指標 | 読むログ | 計算 | 図表 |
|---|---|---|---|
| plan 1 回の所要時間 | `ev: plan` の `data.llm_s` | 値の分布と平均 | 図 1、表 1 |
| plan の回数 | `ev: plan` の行数 | 10 分あたりの行数 | 表 1 |
| 計画が古いまま行動していた時間の割合 | 新しく足す `ev: plan_stale`（計画を作った時刻と使った時刻） | 計画を作ってから 10 秒以上たった行動の秒数 ÷ ゲームの長さ | 図 2、表 1 |
| 正規化スコア | `score.json` の `normalized` | そのままの値 | 図 3、表 1 |

## 結果

**図 1　plan 1 回の所要時間の分布**

![plan 1 回の所要時間の分布](figure/fig_plan_time.png)

**図 2　計画が古いまま行動していた時間の割合**

![計画が古いまま行動していた時間の割合](figure/fig_stale.png)

**図 3　条件ごとの正規化スコア**

![条件ごとの正規化スコア](figure/fig_score.png)

**表 1　条件ごとのまとめ**

| 条件 | plan 1 回の平均（秒） | plan の回数 | 計画が古いまま行動していた時間の割合 | 正規化スコア |
|---|---|---|---|---|
| 今の設定 | 17 | 35 | 60% | 0.003 |
| 入力を減らした設定 | 6 | 90 | 20% | 0.02 |

## 結果の読み方

| 仮説 | 見る結果 | どうなったら | 判断 |
|---|---|---|---|
| 1 | 図 2 の「今の設定」 | 計画が古いまま行動していた時間の割合が半分以下 | 課題が小さいので、plan の入力を減らす工夫は実装しない |
| 2 | 図 1 と表 1 | 入力を減らした設定でも、plan 1 回の所要時間の分布が今の設定と変わらない | plan の遅さの原因は入力の量ではないと判断し、別の原因を調べる |
| 3 | 図 2 と表 1 | plan の回数は増えたが、計画が古いまま行動していた時間の割合が下がらない | plan の回数は、計画の古さの主因ではないと判断する |
| 4 | 図 3 と表 1 | 入力を減らした設定の正規化スコアが、今の設定より [TBD] 以上高い | 入力を減らした設定を採用する |
| 4 | 図 2 と図 3 | 計画が古いまま行動していた時間の割合は下がったが、正規化スコアが変わらない | 計画の古さは、スコアが低い主因ではないと判断する |
````

図 1 is a single figure with the bars of the two conditions side by side for each bin of the time (0〜5 秒, 5〜10 秒, …). 今の設定 is grey, 入力を減らした設定 is coloured and hatched, and the figure has a legend and value labels. 図 2 and 図 3 use the same colours and patterns, again with one bar per condition in a single figure. The experiment has one target (blarglike), so there is no breakdown per target.

Two things to notice. 「計画が古いまま行動している時間が長い」 has not been measured, so it is not under 「課題」: it is 仮説 1, and the first row of 「結果の読み方」 says what to do if it is false. And every hypothesis has a figure or table that shows it and a row that decides it.
