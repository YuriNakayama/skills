---
name: standalone-sentences
description: >-
  For software, ML and other computer-science documents (experiment plans and results, design
  docs, READMEs, incident reports, API docs, analysis reports), in Japanese or English: find
  sentences, headings, table cells and labels that cannot be understood when read alone, and
  rewrite them so each one carries its own meaning. It catches omitted subjects or objects,
  unresolved references, undefined terms, words used in a private sense, engineer slang and
  home-made words where computer science has a standard term (「返事」 for a model's 出力,
  「落ちる」 for 異常終了する), and numbers with nothing to compare against. It also builds or trims
  the glossary at the top. Use it whenever the user says "単体で理解できない文章を直して",
  "文章だけで意味が通るようにして", "主語を補って", "未定義語を直して", "独自用語を直して",
  "一般的な用語に直して", "用語を定義して", "何を指しているか分からない", "make this self-contained",
  "fix unclear sentences", "define the terms", and also after you write or shorten a technical
  document that others will read in parts, because shortening is when subjects and definitions
  get dropped. Not for non-technical text (minutes, legal, medical, marketing copy).
---

# standalone-sentences

Readers of technical documents rarely start at the top. They land on one table row, one heading
or one bullet from a link or a search, without the author's context. A sentence that only makes
sense to someone who remembers the rest of the document, or the conversation that produced it,
fails that reader. This skill finds those sentences and repairs them.

Scope: computer-science documents only. Reply to the user in the language they use. Keep the
document in its own language.

## The reader

Apply every test in this skill against one reader: **an engineer in the same field who is not on
this project.** They know the field's standard vocabulary (API, cache, epoch, p95, OOM, recall).
They do not know this project's names, labels, abbreviations, history or conventions.

## The test

Take one unit of text and ask: **could that reader, seeing only this unit, say who or what does
what to what?**

What counts as one unit:

| Text | The unit is |
|---|---|
| Sentence in a paragraph | The sentence, plus the sentence before it if a pronoun points there |
| Bullet | The bullet together with the heading it sits under |
| Table cell | The cell together with its column header and its row label |
| Heading, chart title, legend, caption | The text alone |

A noun heading (「設定」, "Metrics") or a cell holding only a value (`14:02`, `180 ms`, `512`)
passes when the reader can tell what it names or measures from the unit as defined above. Do not
turn such cells into sentences.

## Problems to find

| Problem | How to recognise it | Example | Repair |
|---|---|---|---|
| Omitted subject or object | A verb whose doer or target is missing. Japanese drops them freely; headings and table cells drop them most | 「読めなかった回は何もしない」 | 「actor の出力から操作を取り出せなかった回は、ゲームに何も操作を送らない」 |
| Unresolved reference | これ・それ・同上・上記・前者・this・it・the above, or "the problem", "the change", with nothing in the unit to point at | 「同上の並列数」 | 「画像を縮小する処理の並列数」 |
| Undefined term | A project name, label, condition name or ad-hoc abbreviation (C9, 課題 3, 条件 B, "HN") that the reader would not know and the unit does not explain | 「C9 を case4 で直す」 | 「点が伸びなくなっても coach の指示が変わらない問題（C9）を case4 で直す」 |
| Private usage | An ordinary word used in a sense only the author's team shares | 「固まった」 to mean "the screen did not change after an operation" | State the meaning in plain words |
| Non-standard word | Computer science has a standard term and the document uses a home-made word or engineer slang | 「モデルの返事」「サーバが落ちた」 | 「モデルの出力」「サーバが異常終了した」 (see "Use the standard term") |
| Dangling comparison or number | "improved", "+3.1%", "38%", "→ 0.3%" without what is measured, of what, compared with what | 「+3.1% 改善」 | 「条件 B の Recall@50 が、条件 A に対して相対で 3.1% 上がった」 |
| Compressed noun chain | Nouns stacked with の, or with no particles, so the relation between them is lost | 「警告の先の動作」 | 「警告が付いた後に actor が送った操作」 |

## What to leave alone

- **Identifiers and anything reproduced from a system.** Class, function, file, config-key,
  log-key and metric names, column names, error messages, UI labels, commands, code and quoted
  logs or messages stay exactly as they are, because the reader will search for them. If one
  needs explaining, add the explanation beside it; never rename it.
- **References.** Commit hashes, version numbers and ticket IDs are references, not terms. Add
  what they refer to only when the unit does not already say.
- **Established abbreviations and field vocabulary** the reader knows (p95, OOM, TTL, GPU).
  Expand abbreviations the author invented.
- **Pronouns inside a paragraph** whose referent is in the previous sentence.
- **Terms in the glossary.** Once a term is defined in the glossary it may be used bare anywhere
  in the document, including headings and table cells. Write it out in full only in the document
  title and in a summary section, which are the parts most often lifted out of the document.

Do not expand everything. A document where every sentence repeats its context is harder to read.

## Use the standard term

When computer science already has a standard term for a concept, use it, even if the reader could
guess the meaning of the word written. Do not keep the home-made word and define it in the
glossary: the standard term needs no definition, and the glossary is for things that have no
standard name.

**What counts as standard:** the term used in the official documentation, specification or
textbooks of the tool or sub-field. Engineer slang is not standard in a written document, however
common it is in speech.

| Written | Standard term |
|---|---|
| モデルの「返事」 | 出力 |
| モデルへの「質問」「お願い」 | 入力（プロンプト） |
| 「棚」「置き場」 (stored results reused later) | キャッシュ |
| 「覚えすぎ」 | 過学習 |
| 「当たり」「外れ」 (examples of the right / wrong class) | 正例、負例 |
| 「周」「回し」 (passes over the training data) | エポック |
| 「答え合わせ用」 (data held out for scoring) | 評価用データ |
| 「落ちる」「死ぬ」 / "blew up", "fell over" | 異常終了する / crashed |
| 「叩く」 / "hit the endpoint" | 呼び出す、リクエストを送る / call, send a request to |
| 「弾く」 | 拒否する |
| "the box" | the host, the server |

How to apply it:

- **Replace it everywhere in the prose**: body, headings, tables, glossary, and the text in
  charts (fix the script that draws the chart and re-render). A half-replaced document has two
  words for one thing.
- **Do not touch identifiers.** If the code calls the cache `Shelf`, write 「キャッシュ（コード上は
  `Shelf`）」 once, at the first use in the body, so the prose and the code stay connected. Keep
  this note out of the title and the one-line description.
- **Use a loanword when the loanword is the standard term** (キャッシュ, エポック), even in a document
  that otherwise avoids katakana. The document's register only decides between forms that are
  equally standard.
- **Name the exact metric.** 「精度」 can mean accuracy or precision; write 正解率, 適合率, RMSE.
  Short forms of metric names (R@50 for Recall@50) are not established abbreviations: write
  the full name in prose, keep the short form only in table headers and charts where space is
  tight, and state the pairing once (「Recall@50（表では R@50）」).
- **Check for a collision.** If the standard term is already used in the document for something
  else, rename one use so each word keeps one meaning. Example: after 返事 → 出力, 「入力」 pairs
  with it as "what the model receives", so keys and clicks sent to a game become 「操作」.
- **Qualify a term that has more than one meaning**, once, at first use, by what it belongs to in
  this document: カタログカバレッジ or テストカバレッジ, 損失関数の温度 or サンプリング温度. If the document
  does not show which one is meant, ask.
- If you cannot tell which standard term the author means, ask instead of replacing.

## The glossary at the top

Some terms cannot be explained inline every time: names the implementation or the experiment is
built around, used throughout the document. Define those once in a glossary at the top.

| The term is | Do this |
|---|---|
| Undefined, central to the implementation or the experiment design (a component, a field the model writes, a log name, an experiment-condition label), and used in several sections | Add a glossary row. If some members of a set are defined (TRY, RESULT) and others are not (PLAN), define the rest of the set |
| Explained in a few words and used once or a few times | No glossary row. Say it in plain words where it appears (「最高値」 → 「点の最高値」) |
| A home-made word or slang for something the field already names | No glossary row. Replace it with the standard term |
| Field vocabulary the reader knows | Leave it |

Size:

- About 10 rows is the ceiling, not a target. A long glossary is not read, and then the reader
  meets every term undefined anyway. With more candidates than that, keep the ones needed to
  follow the main argument and write the rest out at the point of use.
- With fewer than about 3 qualifying terms, do not create a glossary; define each at first use.
  A term defined at first use may then be used bare, like a glossary term, except in the title
  and summary.
- Terms defined together share one row (「TRY / RESULT」) and count as one.
- If an existing glossary has rows that fail the table above, remove them and write the term out
  inline.

## Procedure

1. **Read the whole document** and anything it relies on for definitions (its glossary, documents
   it links to, the code or data it describes). List every project-specific term with how many
   times it appears and whether it is defined; this list drives the glossary decisions.
2. **List the problems before editing**: location, the text as written, the problem, and what the
   reader cannot tell. Give headings, table cells, bullets, captions and chart text extra care;
   authors compress hardest there.
3. **Recover the intended meaning from evidence**: surrounding text, glossary, the code, logs or
   data described. If you cannot recover it with confidence, do not guess: add nothing to the
   unit and put a question to the author (use the question tool if there is one). A confident
   wrong expansion is worse than the original, because nobody questions it later. In such a
   unit, still replace a non-standard word when its standard term is certain (「弾く」 → 「拒否する」),
   and list the unit under the questions so the half-repaired state is visible.
4. **Rewrite.** Add the missing doer, target, referent or definition in the fewest words that
   work; prefer naming the thing over a parenthetical. Replace non-standard words. Update the
   glossary. Keep the author's facts, numbers, claims and conclusions unchanged: this skill
   changes how something is said, never what is said, even when a claim looks wrong.
   When a claim lacks its metric (「B が一番良かった」), attach one only if the document's numbers
   identify it uniquely; if two metrics disagree, keep the claim as written and ask.
   Add only what the reader needs to pass the test. If a repair makes a sentence several times
   longer, split it or move the definition to where the term first appears.
5. **Re-test each rewritten unit** against the reader, and check that the rewrite introduced no
   new undefined term.
6. **Keep wording consistent** across the document, its charts and files that repeat the same
   names (for example a README table that lists the same items). Tell the user about any place
   you could not update.

## Output

When the user asks only for a check, report without editing. Otherwise edit the file and report,
in the user's language, in the order the units appear:

| Location | Original | Problem | Rewritten |
|---|---|---|---|

- Translate the column headers into the user's language (場所・元の文・問題・直した文).
- Location is a line number or heading, linked if the interface supports links.
- Problem is one short phrase saying what the reader could not tell (「誰が何を読めなかったかが無い」).
- If more than about 20 units changed, show the 10 most important and give the count of the rest.
- List each standard-term replacement as one line: old word → new word, number of places.
- List the glossary changes: terms added, terms removed and written inline, final row count.
- List separately the units left unchanged because the meaning was unclear, each with the
  question for the author.

## Worked examples

**A table row in an experiment plan** (glossary defines actor and 警告):

> | 2. 読めなかった回は何もしない | 警告が付いている間は skip | 止まった状態が続く |

The reader cannot tell who failed to read what, who does nothing, or what stays stopped.

> | 2. actor の出力から操作を取り出せなかった回は、ゲームに何も操作を送らない | 警告が付いている間は、操作を取り出せなかった回の操作を送らない（skip） | 画面が止まった状態で操作も止まるので、止まった状態がさらに続く |

`actor` and 警告 stay bare because the glossary defines them.

**Bullets in a README** (the code has a class `Shelf`):

> - 棚が一杯になったら古い順に捨てる。
> - 落ちたら supervisor が起こす。

「棚」 is a home-made word for a cache; 「落ちたら」 is slang with no subject; 「起こす」 has no object.

> - キャッシュ（コード上は `Shelf`）が一杯になったら、古い画像から順に削除する。
> - サーバのプロセスが異常終了したら、supervisor がプロセスを再起動する。

The first bullet still leaves two things open, and the document does not answer them, so they go
to the author as questions instead of being filled in: what "full" is measured by (a size limit
or a count), and whether "old" means stored earliest or used least recently.

**A result line in an ML report**:

> B は +3.1% 改善、カバレッジは 31% → 24%。

The reader cannot tell what B is, which metric rose, against what, or which coverage is meant. If
the report defines the conditions, write: 「条件 B（負例を難しいものに替えた学習）の Recall@50 は、
条件 A に対して相対で 3.1% 上がった。推薦に 1 回以上出た商品の割合（カタログカバレッジ）は 31% から
24% に下がった。」 If the report does not say whether 3.1% is relative or absolute, leave the number
as written and ask the author.
