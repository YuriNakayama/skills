---
name: replay-viewer
description: Skill that replays Orbit Wars match logs in the browser. It covers local self-play logs (data/lake/selfplay) and scraped Kaggle episodes (data/lake/kaggle_episodes). The user picks the source, the filter conditions and the match through AskUserQuestion, and the match is played in the kaggle_environments HTML player. Invoke it when it is started explicitly with `/replay-viewer`, or on requests that mean the user wants to watch a recorded match, such as 「リプレイを見たい」「対戦ログを再生」「self-play の試合を可視化」「Kaggle のエピソードを見たい」「match_id ◯◯ を再生」. It is for checking one match at a time interactively.
---

# replay-viewer

This skill lets the user pick one recorded Orbit Wars match and replays it in the browser.
It starts on explicit invocation (`/replay-viewer`) or on requests like 「リプレイを見せて」.

Write everything the user reads in Japanese: AskUserQuestion questions, option labels and descriptions, tables and messages. The Japanese phrases quoted in this file are the text to show.

## Prerequisites

- The index and the replays are managed by DVC. At the start, if `data/lake/selfplay/matches/` or `data/lake/kaggle_episodes/matches/` is empty, tell the user to run `uv run --directory backend dvc pull`
- For playback, use `kaggle_environments.Environment.render(mode="html")` as it is. Do not write a new visualization
- The scripts must run under `backend/`, so always call them in the form `uv run --directory backend python <script>`

## Sequence

When the user says something like 「リプレイ見たい」, run the steps below from the top.
Do not ask the user about decisions along the way; proceed only on the answers to the options you presented with AskUserQuestion.

### Step 1 — Choose the source

In the first AskUserQuestion, ask one question: 「どのデータソースを見るか」.

| label | Contents |
|-------|------|
| `selfplay` | Self-play logs under `data/lake/selfplay` |
| `kaggle` | Scraped Kaggle episodes under `data/lake/kaggle_episodes` |
| `both` | Both, merged in time order |

### Step 2 — Filter conditions

In the second AskUserQuestion, ask for the filter conditions as a multi-select.
All of them are optional. Pass only the specified items as script arguments.

- `mode` — e.g. `1v1` / `ffa`. Free input through Other
- `agent` — partial match on the agent name (e.g. `baseline_v4`, `case4`)
- `winner` — player index of the winner (0..3)
- `limit` — number of rows to show (default 20)

If the user chooses 「特に絞らない」, proceed with only limit=20.

### Step 3 — Get the list and choose a match_id

Call `scripts/list_matches.py` and get the top N filtered matches as JSON.

```bash
uv run --directory backend python ../.claude/skills/replay-viewer/scripts/list_matches.py \
    --source <source> [--mode <mode>] [--agent <substr>] [--winner <idx>] --has-replay --limit <N>
```

**When to use `--has-replay`**:
- General requests like "I want to watch the latest replay": add `--has-replay` (the default). This prevents
  the user from choosing a match that has no replay payload and getting stuck in Step 4
- However, when the user asks for a replay that satisfies *a specific agent / winner condition* and adding
  `--has-replay` gives 0 matches (old self-play whose payload was not uploaded to DVC), **remove** `--has-replay`.
  As long as the matchup and the seed remain in the index, the match can be replayed with the Step 5 fallback

When there are 0 candidates, remove `--has-replay` and retry → if there are still 0, tell the user to run DVC pull or loosen the filters

Show the returned JSON as a readable table (number / started_at / mode / agents / winner / turns), and
in the third AskUserQuestion have the user choose the one match to replay.

If there are 4 candidates or fewer, put them directly into the AskUserQuestion options.
If there are 5 or more, branch, for example the top 3 + 「番号で指定」, and accept a number or a match_id typed directly through Other.

If there are 0 candidates, tell the user whether to loosen the filters or whether DVC pull is needed, and end.

### Step 4 — Replay

Pass the chosen `match_id` and `source` to `scripts/render_replay.py`.

```bash
uv run --directory backend python ../.claude/skills/replay-viewer/scripts/render_replay.py \
    --match-id <match_id> --source <source>
```

The script writes `/tmp/replay-viewer/<match_id>.html` and opens it in the default browser.
Tell the user the path printed on the last line (for environments where the browser does not open automatically).

A banner that identifies the agents stays fixed at the top of the HTML: the seat labels `P1 / P2` with the agent name, version and score,
👑 on the winner, and each player's color matches the plate color (P1=magenta / P2=teal / P3=orange / P4=blue).
This is because the official Kaggle player shows the seats only as `Player 1 / Player 2`,
so the banner makes it clear at a glance which seat is which agent.
When the match was replayed through rerun_match.py, the banner also shows `source=selfplay (rerun)` and a note with the recorded vs observed winner.

### Step 5 — Fallback when the replay is missing (selfplay only)

When the user searched in a way that does not need `--has-replay`, or specified a particular match_id directly, and
`render_replay.py` returns exit code 4, **do not skip**; go on to the following fallback.
For self-play, the index records `seed` and `agent_*_name`, so rerunning the match with the same seed
restores the HTML (the agent code is loaded by `resolve()` in `backend/src/dataset/selfplay/agents.py`).

```bash
uv run --directory backend python ../.claude/skills/replay-viewer/scripts/rerun_match.py \
    --match-id <match_id> --source selfplay
```

When the user's request includes a winner condition such as "a specific agent won", and in the first rerun
recorded_winner and observed_winner differ, add `--require-winner-name <agent>`.
The script goes through the other rows of the same matchup in descending `started_at` order and tries up to
`--max-attempts` times (default 20) until a seed that satisfies the winner condition appears.

```bash
uv run --directory backend python ../.claude/skills/replay-viewer/scripts/rerun_match.py \
    --match-id <match_id> --source selfplay --require-winner-name baseline_v4
```

Notes:
- The rerun assumes that the agent code is the same as it was at the time. If the code differs a lot, the winner changes, but
  the retry logic above finds and returns "a seed that the agent also wins with the current code"
- A Kaggle episode (`source=kaggle`) was run externally, so it cannot be reproduced locally. If `render_replay.py`
  exits with 4, tell the user to run DVC pull or to choose another match

### Step 6 — Offer the next match

After producing the replay HTML for one match, **do not end there**; use AskUserQuestion to offer 「次に何を見るか」.
The user usually chooses one of "one more match with another seed", "another agent" or "end", so offer these as 4 options or fewer.

Build the options **concretely from the context of that match**. Generic options alone, such as "watch one more / end",
carry little information and are hard for the user to choose from. Put together 2 to 4 options based on the remaining candidates from the list_matches
result obtained in Step 3 and on angles that follow naturally from the match just watched.

Example (match just watched: il_v1 vs baseline_v1, winner=baseline_v1). The labels are the Japanese text to show:

| label | What to do |
|-------|------|
| 同じ matchup の別 seed (例: seed298) | Replay the second entry of list_matches |
| 別 agent の試合 (baseline_v4 vs baseline_v5 など) | Restart from Step 3, change the agent filter and choose again |
| 同じ agent の勝ちパターンを見たい (例: il_v1 が勝った試合) | Add winner=0 to the filters and restart from Step 3 |
| 終了 | Stop here |

What to look at when building the options:
- The remaining candidates of the list obtained in Step 3 (the cheapest, because they were already hit)
- Conditions adjacent to the filters the user specified at first (e.g. `winner=0` if they watched with `winner=1`,
  another agent of the same matchup if they watched agent X, the one before if they watched the latest)
- Interesting features of the match just watched (extremely long/short, a large score difference, and so on)

Stop only when the user chooses 「終了」. Otherwise jump to the relevant step among Steps 3 to 5 and
continue the loop. The HTML files under `/tmp/replay-viewer/` may be reused (no need to regenerate for the same match_id).

## Output schema of list_matches.py

```json
[
  {
    "match_id": "selfplay_run_42_match_3",
    "source": "selfplay",
    "mode": "1v1",
    "started_at": "2026-04-19T03:11:08Z",
    "turns": 287,
    "winner": 0,
    "draw": false,
    "elapsed_sec": 11.4,
    "episode_id": -1,
    "agents": [
      {"idx": 0, "name": "baseline_v4", "version": "case4", "score": 32},
      {"idx": 1, "name": "baseline_v1", "version": "case1", "score": 8}
    ]
  }
]
```

When `source = kaggle`, `episode_id >= 0` and `match_id = kaggle_ep_<episode_id>`.

## Error handling

- list_matches.py returns `[]`:
  - First remove `--has-replay` and retry (old self-play whose payload is not in DVC). If the retry hits, go directly to Step 5 (rerun_match.py)
  - If it is still `[]`, tell the user to loosen the filters or run `uv run --directory backend dvc pull`
- render_replay.py exits with 2 → the data root itself does not exist. Tell the user to run DVC pull
- render_replay.py exits with 4 → the match_id is in the index but there is no replay payload. For selfplay, fall back to rerun_match.py in Step 5; for kaggle, DVC pull or another match
- rerun_match.py exits with 5 → the `--require-winner-name` retries reached the limit. Tell the user to increase `--max-attempts` or that the agent code has changed too much
- Environments where the browser does not open → tell the user the printed path `/tmp/replay-viewer/<match_id>.html` as it is (non-macOS, over SSH, etc.)

## What this skill does not do

- Replaying several matches at once or showing them in a grid
- Customizing the look of the replay HTML (the official player is used as it is)
- Collecting new logs (running self-play / scraping Kaggle is the job of other skills/CLIs)

Extend this skill if these become necessary in the future. For now it focuses on "choose one match and open it".
