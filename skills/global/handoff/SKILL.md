---
name: handoff
description: Move a running agent session (its project files and conversation) between the user's Mac and their remote devbox with the `handoff` command, including moving the current session itself. Use when the user says "このセッションを開発機へ", "リモートに移して", "開発機で続けたい", "Mac に戻して", "ローカルに戻して", "〇〇を開発機へ移して", "〇〇を Mac に戻して", "handoff", "move this session to the devbox/Mac", or asks which sessions are on which machine. Not for copying single files or deploying code.
---

# handoff: セッションを Mac と開発機のあいだで移す

`handoff` コマンドは、プロジェクトの作業ツリーと会話記録を移し、移した先で Remote Control 付きで再開する。
転送は必ず Mac 側で実行される。開発機のセッションは「Mac へ戻す依頼」を置くだけで、Mac の常駐ウォッチャーが拾って転送する。

## 最初に確認すること

```bash
handoff status
```

1 行目の `side:` で、今いるのが `mac` か `devbox` かが分かる。`command not found` なら、handoff が入っていないと利用者に伝えて終える（Mac では `bin/handoff install`、開発機は Mac から `handoff install-remote`）。

## 依頼ごとの手順

どの手順でも、まず `--dry-run` の結果を利用者に要約して見せ、「実行して」などの返事を得てから本番を実行する。利用者が最初の依頼で「確認なしで」と言っていれば dry-run の確認は省いてよい。

### 「このセッションを開発機へ」（side が mac）

1. `handoff push --self --dry-run`
2. 要約を見せて確認を取る（プロジェクト、セッション名、ファイル数と大きさ、一緒に送る秘密情報のファイル名）
3. `handoff push --self`
4. 出力どおりに報告する（移した先のセッション名、アプリか claude.ai/code で開くこと）。そのあと「以後はこのセッションでは作業しません」と伝え、ターンを終える。このセッションでは以後ファイルを変えない（ガードのフックも止める）

### 「このセッションを Mac へ」（side が devbox）

1. `handoff request pull --self`（依頼を置くだけなので dry-run は不要）
2. 「Mac への移動を依頼しました。Mac が起きていれば 1 分ほどで移ります。移った先は同じ名前のセッションです。」と伝え、**すぐにターンを終える**。これ以上ツールを使わない。Mac 側はこのセッションの記録が止まってから終了させるため、作業を続けると移動が遅れる

### 「〇〇を開発機へ」「〇〇を Mac に戻して」（side が mac。操作用セッションなど）

- 〇〇にはプロジェクト名（`~/project` 直下のディレクトリ名）か、アプリに出るセッション名を渡す
- 開発機へ: `handoff push "〇〇" --dry-run` → 確認 → `handoff push "〇〇"`
- Mac へ: `handoff pull "〇〇" --dry-run` → 確認 → `handoff pull "〇〇"`
- 移し元のセッションが動いている（直近 30 秒に更新がある）と push は止まる。止めてもらってから再実行する

### side が devbox で、ほかのセッションを移したいと言われたとき

開発機からは Mac に届かないため、ここでは実行できない。スマホなら Mac の操作用セッション「workbench」に頼むよう案内する。

## 移した後の Remote Control

移した先のセッションは、元のセッションと同じ claude.ai/code の接続先に再接続する。元のセッション（Mac のデスクトップアプリのセッション）の Remote Control がつながったままだと、元の方が応答し続け、claude.ai/code やスマホから移した先を操作できない。

- push の後、元のセッションの Remote Control を切る。デスクトップアプリのセッション管理のツール（Remote Control の切り替え）が使えればそれで切り、使えなければ利用者に、デスクトップアプリでそのセッションの Remote Control を切ってもらう
- 自分自身を移した場合（`--self`）も同じ。自分の Remote Control を切ると、利用者はスマホからこのセッションに戻れなくなるが、移した先が同じ名前で出る

## 出力の読み方と対応

| 出力 | 対応 |
| --- | --- |
| `secrets sent with the project` | プロジェクトと一緒に送る秘密情報のファイル名。dry-run の要約で利用者に示す（値は読まない・表示しない）。送りたくないものがあれば、`.handoffignore` に書くよう提案する |
| `LARGE` | 送る量が 1GB を超える。取り直せるデータを `.handoffignore` に書くか、利用者が了承すれば `--large` を付けて再実行する |
| `removed on the devbox` / `removed on the Mac` | 移し元で消したファイルを移し先でも消した。消したものは出力の退避場所に残っている |
| `CONFLICT` | Mac 側が移動後に変わっている。変わったファイルを示し、どちらを残すか利用者に聞く。`--force` は利用者が選んだときだけ使う（Mac 側は退避される） |
| `NOT READY: … has not trusted` | 移す前に止まった（何も移していない）。承認や設定は最初にまとめる方針なので、利用者自身の端末で `handoff setup` を一度実行してもらうよう案内する（対話が要るので代わりに実行しない）。どこまで済んでいるかは `handoff setup --check` で自分で確かめる |
| `ACTION NEEDED ... trust` / `... question with choices` | 移した先のエージェントが確認を求めている。**代わりに答えない**。利用者に `tmux attach -t <名前>` で答えてもらう |
| `was active ...s ago` | 移し元のセッションがまだ動いている。止めてから再実行する |
| `is owned by` / `already active` | すでに反対側にある。`handoff status <project>` で状況を示す |

## してはいけないこと

- フォルダ信頼や権限の確認プロンプトに、tmux の send-keys などで代わりに答えること
- `--force` や `status --repair` を、利用者の明示的な指示なしに使うこと
- 秘密情報（`.env`、tfstate、tfvars、鍵、トークン）を handoff 以外の方法で送ること。秘密情報のファイルの中身を読んだり表示したりすること
- 移した直後に、キャッシュの作り直し（ログの最後が `prepare: done`）を待たずに依存関係の要る処理を動かすこと
