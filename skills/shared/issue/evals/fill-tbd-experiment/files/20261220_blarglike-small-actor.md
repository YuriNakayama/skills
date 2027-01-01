# blarglike: actor のモデルを小さくする実験 — アウトプットイメージ

## 用語

| 用語 | 意味 |
|---|---|
| actor | 画面を見て操作を出力する VLM の呼び出し |
| `late_frames` | actor の出力が届いた時点で、入力にした画面から何フレーム進んでいたか |

## 課題

- actor が 1 回平均 0.9 秒かかり、出力が届くまでに平均 12 フレーム進んでいる（`docs/report/20261215_blarglike.md` の実測値）。

## 仮説

- actor を小さいモデルにすると、actor 1 回の所要時間が短くなり、`late_frames` が減る。
- `late_frames` が減ると、スコアが上がる。

## アプローチ

| 工夫 | 中身 | 元にした根拠 | 変える場所 |
|---|---|---|---|
| actor を小さくする | actor のモデルを [TBD] 小さいモデル に替える。planner はそのまま | なし | [TBD] ベースの case の設定ファイル |

## 条件

| 条件 | 内容 |
|---|---|
| 今の設定 | [TBD] ベースの case |
| 小さい actor（[TBD]） | 今の設定の actor を [TBD] 小さいモデル に替える |

## 検証に使うログ

ログは `data/output/<run_id>/events.jsonl`（1 行 1 イベント。`ev` がイベントの種類）。

| 指標 | 読むログ | 計算 | 図表 |
|---|---|---|---|
| actor 1 回の所要時間 | `ev: step` の `data.think_s` | 平均 | 表 1 |
| `late_frames` | `ev: step` の `data.late_frames` | 値の分布と平均 | 図 1、表 1 |
| スコア | `score.json` の `score` | そのままの値 | 表 1 |

## 結果

**図 1　`late_frames` の分布**

![late_frames の分布](figures/20261220_blarglike-small-actor/fig_late_frames.png)

**表 1　条件ごとのまとめ**

| 条件 | actor 1 回の平均（秒） | 平均 `late_frames` | スコア |
|---|---|---|---|
| 今の設定 | 0.9 | 12 | 4 |
| 小さい actor（[TBD]） | 0.3 | 3 | 9 |

## 読み方

| 見る結果 | どうなったら | 判断 |
|---|---|---|
| 図 1 | 小さい actor でも `late_frames` の分布が変わらない | 遅れの原因は actor の所要時間ではないと判断する |
| 表 1 | スコアが今の設定より [TBD] 以上高い | 小さい actor を採用する |
| 図 1 と表 1 | `late_frames` は減ったが、スコアが変わらない | 遅れは主因ではないと判断する |
