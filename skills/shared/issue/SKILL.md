---
name: issue
description: >
  Create GitHub issues from a short user request with `gh issue create`, written in
  Japanese and optimised for readability. Use whenever the user wants to file, open,
  raise or record an issue, ticket or TODO on GitHub — "issue にして", "issue を作って",
  "issue 立てて", "チケット化して", "後でやるので issue に残して", "バグとして登録して",
  "実験の issue を立てて" — even when they only name the problem in one line and never
  say "GitHub". Picks a template by kind (bug / enhancement / experiment), fills
  anything undecided with [TBD] instead of guessing, links related existing issues,
  splits independent problems into separate issues when that reads better, and creates
  them without a draft round-trip; an issue with open [TBD] items gets a "[TBD] " title
  prefix. Every issue also gets an agreed picture of the result with placeholder data,
  committed to a feature/ branch and linked: an "output image" for experiments, a
  "verification image" (docs/develop/evidence/issue/...) for bugs and enhancements. Also use it to fill in the [TBD]
  items of an existing issue later — "#12 の TBD を埋めて", "TBD を埋めたい", "未定だった
  ところが決まった" — updating the body, the linked image and the title prefix. Not for
  pull requests or for commenting on / closing issues.
---

# Issue Creation

ユーザーの短い依頼文から GitHub issue を作り、すぐに `gh issue create` する。

**最優先は読みやすさ。** 詳しさや網羅性より、あとで読んだ人（多くはユーザー本人）が 10 秒で「何の話で、何をすれば終わりか」を掴めることを優先する。迷ったら短く、分かりやすい方を選ぶ。

## 前提

- 依頼文そのものが作成の承認。下書きを見せて確認を取る往復はしない（ユーザーの希望）。検証イメージ・アウトプットイメージの PR を作ること（手順 8）もこの承認に含む。PR のマージは含まない。
- 決まっていないことがあっても止まらない。未定の箇所は `[TBD]` と書いて issue を作り、タイトルの頭に `[TBD] ` を付ける。後から「TBD を埋める」の手順で埋める。
- 対象リポジトリは作業ディレクトリの git remote。別リポジトリを指定されたらそれに `--repo owner/name` で作る。
- 本文・検証イメージ・アウトプットイメージに秘密情報を書かない: API キー、トークン、`.env` の中身、S3 バケット名、AWS アカウント ID、個人のメールアドレス。必要ならぼかす（「DVC バケット」など）。

## 手順

### 1. リポジトリとラベルを確認

```bash
gh repo view --json nameWithOwner,visibility,defaultBranchRef
gh label list --limit 100
```

ラベルは**既存のものだけ**使う。新しいラベルは作らない。担当者は付けない。

### 2. 種類を決める

| 種類 | 目安 | ラベル |
|---|---|---|
| bug | 動かない・結果がおかしい・落ちる | `bug` |
| enhancement | 新機能・改善・リファクタ・ドキュメントの追加や修正 | `enhancement` |
| experiment | 仮説を試す・比較する・計測する | `experiment` があればそれ、無ければ `enhancement` |

ドキュメントの修正も enhancement として作る（`documentation` ラベルは使わない）。当てはまるラベルが無ければラベル無しで作る。

### 3. 分けるかどうか

独立に着手・完了できる課題が複数あれば、原則 1 課題 1 issue に分ける。ただし分けると文脈が切れて**かえって分かりにくくなる**なら 1 つにまとめ、「やること」をチェックリストにする。

- 分ける例: 「ログが出ない件と、README の誤字」→ 無関係なので 2 件
- まとめる例: 「blarglike のスコアが低い。plan が遅いのと敵を避けないのが原因っぽい」→ 1 つの問題の原因候補なので 1 件

### 4. 関連 issue を探す

依頼の要点から 2〜3 語のキーワードを作り、閉じたものも含めて探す。

```bash
gh issue list --state all --search "<キーワード>" --limit 5
```

明らかに関係するものがあれば本文末尾の「関連」に `#番号` で並べる。重複に見えても作成は止めない（ユーザーの希望）が、ほぼ同じ内容なら報告でそう伝える。無関係なヒットは載せない。

### 5. タイトルと本文を書く

**タイトル**
- 日本語、40 文字以内。何についての issue かが単独で分かる名詞句か短文。詳細は本文に回す。
- 良い: `blarglike: 10 分でスコアが 4 しか取れない` / `RunPod 起動時に vCPU 下限を指定できない`
- 悪い: `修正` / `バグ` / `いろいろ改善`
- 書いたら文字数を数える（`python3 -c "print(len('<タイトル>'))"`。英数字・記号・空白も 1 文字）。40 を超えたら、次の順に削って収める: モジュール名やパスを短い呼び名にする（`evaluate.report の HTML` → `レポート`）→ 「run ごとの」のような修飾を本文へ回す → 助詞を詰める。一覧で一目で読める長さにするため。
  - 例: `evaluate.report の HTML に run ごとの LLM トークン数を出す`（45）→ `レポートに LLM トークン数を出す`（19）
- 本文・検証イメージ・アウトプットイメージに `[TBD]` が 1 つでも残るなら、タイトルを `[TBD] <タイトル>` にする。一覧で未定の issue がすぐ分かるようにするため。40 文字の目安は `[TBD] ` を除いた部分で数える。

**本文の書き方**
- 冒頭の「概要」は 1〜2 文。ここだけ読めば話が分かるようにする。
- 箇条書きは 1 行 1 事実、短く。段落の長文は避ける。
- テンプレートの見出しは「関連」以外すべて書く。
- **未定・不明な箇所は `[TBD]` で埋める。** 推測で埋めない。何が未定かを一言添える（例: `[TBD] 使う小さいモデル`）。依頼文に無い方針（表示形式、閾値、締め切りなど）を勝手に決めるより、`[TBD]` にする方が良い。
- 依頼文が短くても、リポジトリを少し見れば分かる事実（ファイルパス、コマンド名）は足してよい。調査に時間をかけすぎない。
- やること・完了条件はチェックボックス `- [ ]` で、終わったか判断できる形にする。
- コード・パス・コマンドはバッククォート。
- 「関連」は関係する issue があるときだけ書く。「なし」とは書かない。

**テンプレート**

bug:
```markdown
## 概要
## 再現手順
## 期待する動作
## 実際の動作
## 完了条件
## 検証イメージ
[example.md](<GitHub 上の URL>)
## 関連
```

enhancement:
```markdown
## 概要
## 背景
## やること
## 完了条件
## 検証イメージ
[example.md](<GitHub 上の URL>)
## 関連
```

bug と enhancement は、着手する前に「直った・できたと確かめたとき、どんな結果が見えるか」を検証イメージで合意する（手順 6）。

experiment（本文はこの 3 つで合意を取る。詳しい結果の形はアウトプットイメージに書く）:
```markdown
## 概要
## 仮説
## アウトプットイメージ
[<ファイル名>](<GitHub 上の URL>)
## 関連
```

### 6. 検証イメージ・アウトプットイメージを作る

どの種類でも、**終わったときに何が見えれば良いか**を仮のデータで先に形にし、ファイルにしてリンクする。着手前に合意し、作業はそれに向かって進めるため。

| 種類 | 名前 | 置き場所 |
|---|---|---|
| bug / enhancement | 検証イメージ | `docs/develop/evidence/issue/<label>_<issue番号>_<name>/example.md` |
| experiment | アウトプットイメージ | 下の「experiment のアウトプットイメージ」 |

**検証イメージ（bug / enhancement）**
- 直した・作ったあとに確かめると何が見えるかを、仮のデータで具体的に書く。例:
  - bug: 再現手順をもう一度実行したときのログやコマンド出力、通るテストの結果
  - enhancement: 新しく出る画面・表・出力の見本（レポートに足す列なら、その表を仮の値で）
- 直す前と後を並べると差が分かるなら並べる。数値のばらつきが論点なら experiment と同じく図を載せる。
- 未定のものは `[TBD]`。下の「書かないもの」は検証イメージにも当てはまる。
- 置き場所の `<label>` は付けたラベル（`bug` / `enhancement`）、`<issue番号>` は作成した issue の番号、`<name>` は英小文字・数字・ハイフンの短い名前（例: `enhancement_42_report-token-count`）。issue 番号が要るので、issue を作ってから書く（手順 7）。

### experiment のアウトプットイメージ

アウトプットイメージは、**実験が終わったときにどんな結果が出ていれば良いか**を、仮のデータで先に形にしたもの。結果を見る前に「何を見て、どうなったら何を決めるか」を合意するために作る。

**中身**（markdown。図の見た目を細かく合意したいときは html）
- 比べる条件と指標を並べた表を、もっともらしい仮の数値で埋める。
- 結果は図を主にして見せる。比較や推移には必ず図を付け、表は正確な値を補うために使う。平均だけでは分からない分布や差が一目で見えるようにするため。
  - 何を図にするか: 時間・スコアなどのばらつきはヒストグラム（例: 返事時間の分布）、条件ごとの比較は棒グラフ、時間に沿った変化は折れ線。
  - 全ての図と表にラベルを付ける: タイトル、単位つきの軸名、凡例（または線と系列の対応）。前後の文章を読まなくても何を示すか分かるようにするため。
  - markdown では mermaid の `xychart-beta` で描く（GitHub 上でそのまま図になる）。凡例が出ないので、条件ごとに 1 つずつ図を分け、`title` で条件名を書く。軸ラベルに単位を入れる。
  - 数値は表と矛盾させない（表の中央値付近に山が来るようにする）。
- 結果の読み方: どうなったら仮説が正しいとみなし、何を決めるか（例: 「スコアが 0.01 以上上がれば新設定を採用」）。決まっていなければ `[TBD]`。
- 比べる条件・指標で未定のものは `[TBD]`。
- 合意に要るもの（何と何を比べるか・何を見るか・どうなったら何を決めるか）だけを書く。読み手が迷わないため。次は書かない:
  - 実行時に決めれば済む細部（seed 数、実行時間、GPU や環境、起動オプション）。`[TBD]` にもしない。
  - 書かなくても分かる断り書き（「※ 数値はすべて仮」、見出しの「（仮）」）。アウトプットイメージである時点で仮だと分かる。
  - 表の下の補足（指標の出どころ、公式スコアではない等の注意）。

**置き場所:** `<pipeline のディレクトリ>/<category>/plan/issue/<yyyymmdd>_<name>.md`（html なら `.html`）。
- `pipeline` ディレクトリはリポジトリ内で探す（例: gga は `backend/pipeline`）。`<category>` はその直下で実験が関わるもの（例: `llm`、`rulebase`）。
- `<yyyymmdd>` は作成日。`<name>` は英小文字・数字・ハイフンの短い名前（例: `blarglike-small-actor`）。日本語は GitHub の URL で崩れるので使わない。
- `pipeline` ディレクトリが無いリポジトリでは `docs/plan/issue/` に置く。

**ブランチ（検証イメージ・アウトプットイメージ共通）:** `feature/<name>` を切ってコミットする。このブランチに入れるのは検証イメージ・アウトプットイメージだけで、issue を作ったらこのブランチの PR を作る（手順 8）。実装や実験の実行は、この PR とは別のブランチで行う。issue の作成と、その issue の作業を分けるため（ユーザーの希望）。
- 1 つの依頼で issue を複数作るときは、全部のファイルを**同じ 1 本のブランチ**に入れる（ブランチ名はまとめた内容を表す `feature/<name>`）。
- ユーザーがブランチを指定したら、それに追加する（既にあれば作らない）。
- 指定が無く、新しく作る名前が既にあれば `-2` などを付ける。

ローカルの作業ツリーには触らず、GitHub API でコミットする。

```bash
default=$(gh repo view --json defaultBranchRef --jq .defaultBranchRef.name)
base=$(gh api "repos/{owner}/{repo}/git/ref/heads/$default" --jq .object.sha)
gh api "repos/{owner}/{repo}/git/refs" -f ref="refs/heads/feature/<name>" -f sha="$base"   # 既存ブランチに足すときは不要
gh api -X PUT "repos/{owner}/{repo}/contents/<path>" \
  -f message="docs: <name> の検証イメージ / アウトプットイメージ" \
  -f content="$(base64 < <ローカルの一時ファイル> | tr -d '\n')" \
  -f branch="feature/<name>"
```

リンクは `https://github.com/<owner>/<repo>/blob/feature/<name>/<path>`。html は GitHub 上ではソース表示になるので、報告でそう伝える。

### 7. 作成する

本文は一時ファイルに書き、引数リストで渡す（本文をシェル文字列に埋め込まない）。

- experiment: アウトプットイメージをコミットしてから、リンク入りの本文で作る。
- bug / enhancement: 検証イメージのパスに issue 番号が要るので、次の順にする。
  1. 「検証イメージ」の下を空けた本文で issue を作り、番号を受け取る。
  2. 検証イメージを `docs/develop/evidence/issue/<label>_<番号>_<name>/example.md` にコミットする。
  3. リンクを入れた本文で `gh issue edit <番号> --body-file <一時ファイル>` する。

```bash
gh issue create --title "<タイトル>" --body-file <一時ファイル> --label <ラベル>
```

ラベル無しなら `--label` を付けない。複数 issue に分けたときは、関連し合う issue 同士を後から作った方の「関連」に書く。

### 8. PR を作る

検証イメージ・アウトプットイメージのブランチを、既定のブランチ向けの PR にする。issue の作成はこの PR のマージで完了とし、実装や実験の実行はここに含めない。

```bash
gh pr create --base "$default" --head "feature/<name>" \
  --title "docs: <issue のタイトルを短くしたもの> の検証イメージ / アウトプットイメージ" \
  --body-file <一時ファイル>
```

- PR の本文は 2〜3 行: 何の issue のファイルか、コードの変更が無いこと、`Refs #<番号>`。`Closes` / `Fixes` は書かない（マージで issue が閉じてしまうため）。
- 1 つの依頼で issue を複数作ったときは、PR は 1 本にまとめ、`Refs` を issue の数だけ並べる。
- マージはしない。ユーザーがマージする。
- ユーザーから「マージした」と伝えられたら、issue 本文のリンクを既定のブランチ向け（`https://github.com/<owner>/<repo>/blob/<既定のブランチ>/<path>`）に書き換えて `gh issue edit <番号> --body-file <一時ファイル>` する。マージ済みのブランチが消えてもリンクが切れないようにするため。

### 9. 報告

作った issue を表で返す。

| # | タイトル | ラベル | URL |
|---|---|---|---|

続けて 1 行ずつ:
- `[TBD]` にした箇所（後で埋める必要があるもの）
- 検証イメージ / アウトプットイメージのリンクとブランチ名
- 作った PR の URL と、マージはユーザーが行うこと。マージしたと伝えれば issue のリンクを既定のブランチ向けに書き換えること
- 実装や実験の実行は、この PR とは別のブランチで行うこと
- `[TBD]` を残した issue は、後で「#番号 の TBD を埋めて」と頼めば埋められること
- 関連として載せた既存 issue、重複の可能性があるもの

## TBD を埋める

「#12 の TBD を埋めて」「未定だった閾値が 0.01 に決まった」のように頼まれたら、既存 issue の `[TBD]` を埋める。新しい issue は作らない。

1. **対象を決める。** 番号が無ければ `gh issue list --search "[TBD] in:title" --state open` で探し、依頼に合うものを選ぶ。候補が複数で絞れなければ聞く。
2. **読む。** `gh issue view <番号> --json title,body,labels`。本文のリンク先の検証イメージ / アウトプットイメージも `gh api "repos/{owner}/{repo}/contents/<path>?ref=<branch>"` で読む（`sha` も控える）。
3. **埋める値を集める。**
   - 依頼文に値があればそれを使う。
   - 無いもの・足りないものは、残っている `[TBD]` を一覧にしてユーザーに聞く（選択肢を出せる質問ツールがあれば使い、リポジトリから分かる候補を推奨として添える）。一度に聞くのは 4 つまで。
   - 「まだ決まっていない」と答えられたものは `[TBD]` のまま残す。推測では埋めない。
4. **書き換える。** `[TBD] <何が未定か>` を決まった内容に置き換える。周りの文は、埋めた値で読みやすくなるよう最小限だけ直す。見出しや構成は変えない。
5. **タイトルを直す。** 本文とリンク先のファイルから `[TBD]` が全部消えたら、タイトル頭の `[TBD] ` を外す。残っていれば付けたまま。
6. **反映する。**
   ```bash
   gh issue edit <番号> --title "<タイトル>" --body-file <一時ファイル>
   ```
   リンク先のファイルを変えたときは、同じブランチに contents API の PUT で上書きする（`-f sha=<控えた sha>` を付ける）。リンクが既定のブランチを指しているとき（手順 8 の PR がマージ済み）は、既定のブランチには直接コミットせず、新しい `feature/<name>-tbd` ブランチにコミットして PR を作る。
7. **報告。** 埋めた項目（前 → 後）、残った `[TBD]`、タイトルが変わったかを短く返す。

## 例

### enhancement

**依頼:** 「blarglike で plan が 1 回 17 秒かかってて遅いので issue にして」

タイトル: `[TBD] blarglike: plan の呼び出しが 1 回 17 秒かかる`（完了条件に `[TBD]` が残るため）
ラベル: `enhancement`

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

**依頼:** 「plan の入力を減らしたら blarglike のスコアが上がるか試したい。実験の issue 立てて」

タイトル: `[TBD] blarglike: plan の入力を減らすとスコアが上がるか試す`（アウトプットイメージに `[TBD]` が残るため）
ラベル: `enhancement`（`experiment` ラベルが無い場合）

```markdown
## 概要
blarglike で plan に渡す入力を減らし、計画の更新が速くなってスコアが上がるかを確かめる。

## 仮説
- plan が 1 回 17 秒かかり、状況の変化に追いつけていない
- 入力を減らせば plan が速くなり、更新回数が増えてスコアが上がる

## アウトプットイメージ
[20261220_blarglike-plan-input.md](https://github.com/<owner>/<repo>/blob/feature/blarglike-plan-input/backend/pipeline/llm/plan/issue/20261220_blarglike-plan-input.md)
```

`backend/pipeline/llm/plan/issue/20261220_blarglike-plan-input.md`:

````markdown
# blarglike: plan の入力を減らす実験 — アウトプットイメージ

## 条件
- 今の設定 / 入力を減らした設定（減らし方は [TBD]）

## 結果

| 設定 | plan 1 回の平均 | plan の回数 | 正規化スコア |
|---|---|---|---|
| 今の設定 | 17 秒 | 35 回 | 0.003 |
| 入力を減らした設定 | 6 秒 | 90 回 | 0.02 |

```mermaid
xychart-beta
    title "今の設定: plan 1 回の所要時間"
    x-axis "所要時間（秒）" ["0-5", "5-10", "10-15", "15-20", "20-25", "25-"]
    y-axis "回数" 0 --> 40
    bar [0, 1, 6, 18, 8, 2]
```

```mermaid
xychart-beta
    title "入力を減らした設定: plan 1 回の所要時間"
    x-axis "所要時間（秒）" ["0-5", "5-10", "10-15", "15-20", "20-25", "25-"]
    y-axis "回数" 0 --> 40
    bar [30, 52, 7, 1, 0, 0]
```

## 読み方
- スコアが [TBD] 以上上がれば、入力を減らした設定を採用する
- plan は速くなったがスコアが変わらなければ、遅さは主因ではないと判断する
````
