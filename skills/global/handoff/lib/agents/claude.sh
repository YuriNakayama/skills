# shellcheck shell=bash
# Claude Code アダプタ。
# 会話記録: ${CLAUDE_CONFIG_DIR:-~/.claude}/projects/<cwd の英数字以外を - にしたもの>/<id>.jsonl と同名ディレクトリ

agent_projects_dir() { printf '%s/projects\n' "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"; }

agent_encode_cwd() { char_subst "$1" '' '-'; }

agent_session_dir() { printf '%s/%s\n' "$(agent_projects_dir)" "$(agent_encode_cwd "$1")"; }

# agent_transcript <cwd> <id>: 会話記録のパス。その cwd の置き場所に無ければ、ID で探したもの
# （その cwd で始めたのではなく、始めた場所から cd してきたセッション）。どちらにも無ければ、その cwd の置き場所
agent_transcript() {
  local f g
  f="$(agent_session_dir "$1")/$2.jsonl"
  if [ ! -f "$f" ] && g="$(agent_transcript_of "$2")"; then f="$g"; fi
  printf '%s\n' "$f"
}

# その cwd で最後に更新されたセッション ID
agent_latest_session() {
  local d f
  d="$(agent_session_dir "$1")"
  [ -d "$d" ] || return 1
  # shellcheck disable=SC2012
  f="$(ls -t "$d"/*.jsonl 2>/dev/null | head -1)"
  [ -n "$f" ] || return 1
  basename "$f" .jsonl
}

# 実行中のセッション自身の ID。Claude Code がツールに渡す環境変数を優先する
agent_current_session() {
  if [ -n "${CLAUDE_CODE_SESSION_ID:-}" ] && agent_cwd_of "$CLAUDE_CODE_SESSION_ID" >/dev/null; then
    printf '%s\n' "$CLAUDE_CODE_SESSION_ID"
  else
    agent_latest_session "$1"
  fi
}

# セッション ID から、そのセッションの最後の cwd を返す（移した後は、移した先の cwd になる）
agent_cwd_of() {
  local f
  for f in "$(agent_projects_dir)"/*/"$1".jsonl; do
    [ -f "$f" ] || continue
    { grep '"cwd":"' "$f" || true; } | tail -1 | jq -r '.cwd // empty'
    return 0
  done
  return 1
}

# セッション ID から会話記録のファイルを返す。記録はセッションを始めた場所の名前のフォルダにあり、
# 作業中に cd した先（cwd）とは限らないので、projects の下を ID で探す
agent_transcript_of() {
  local f
  for f in "$(agent_projects_dir)"/*/"$1".jsonl; do
    [ -f "$f" ] || continue
    printf '%s\n' "$f"
    return 0
  done
  return 1
}

# セッションを始めた場所。記録の cwd のうち、記録の置き場所の名前と一致する最初のもの。
# claude --resume はこの場所で実行しないと会話記録を見つけられない
agent_start_cwd() {
  local f enc c
  f="$(agent_transcript_of "$1")" || return 1
  enc="$(basename "$(dirname "$f")")"
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    if [ "$(agent_encode_cwd "$c")" = "$enc" ]; then printf '%s\n' "$c"; return 0; fi
  done <<EOF
$({ grep '"cwd":"' "$f" || true; } | jq -r '.cwd // empty' 2>/dev/null | awk '!seen[$0]++')
EOF
  return 1
}

# agent_origin <id> [self]: セッションの出どころ。desktop（デスクトップアプリ）か cli（CLI・tmux・SDK）。
# 自分自身（self=1）なら、実行中のセッションが渡す CLAUDE_CODE_ENTRYPOINT を使う（アプリは claude-desktop）。
# ほかのセッションは、会話記録の最後の entrypoint を使う（tmux で再開すると cli に変わる）
agent_origin() {
  local e="" f
  [ "${2:-0}" = 1 ] && e="${CLAUDE_CODE_ENTRYPOINT:-}"
  if [ -z "$e" ] && f="$(agent_transcript_of "$1")"; then
    e="$({ grep -o '"entrypoint":"[^"]*"' "$f" || true; } | tail -1 | sed 's/.*:"//; s/"$//')"
  fi
  case "$e" in claude-desktop) echo desktop ;; *) echo cli ;; esac
}

# この handoff を実行しているのがデスクトップアプリのセッションか（アプリのセッション開始ツールを使えるか）
agent_caller_is_app() { [ "${CLAUDE_CODE_ENTRYPOINT:-}" = claude-desktop ]; }

# セッションの表示名。利用者・アプリが付けた名前を優先し、無ければ自動の名前
agent_session_title() {
  local f
  f="$(agent_transcript "$1" "$2")"
  [ -f "$f" ] || return 0
  { grep -E '"type":"(custom-title|ai-title)"' "$f" 2>/dev/null || true; } \
    | jq -rs '(map(select(.type == "custom-title")) | last | .customTitle) // (map(select(.type == "ai-title")) | last | .aiTitle) // empty'
}

# セッション名から「ID<TAB>cwd」を、新しい順にすべて返す
agent_find_by_name() {
  local name="$1" f id cwd
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    grep -qF "$name" "$f" || continue
    id="$(basename "$f" .jsonl)"
    cwd="$({ grep '"cwd":"' "$f" || true; } | tail -1 | jq -r '.cwd // empty')"
    [ -n "$cwd" ] || continue
    if [ "$(agent_session_title "$cwd" "$id")" = "$name" ]; then
      printf '%s\t%s\n' "$id" "$cwd"
    fi
  done <<EOF
$(command ls -t "$(agent_projects_dir)"/*/*.jsonl 2>/dev/null)
EOF
}

# 最後の会話（時刻付きの記録）からの秒数。名前の付与や Remote Control の接続で書き足される
# 時刻なしの記録は数えない。時刻付きの記録が無ければファイルの更新時刻を使う
agent_idle_age() {
  local f last
  f="$(agent_transcript "$1" "$2")"
  [ -f "$f" ] || { echo 0; return 1; }
  last="$(tail -n 300 "$f" | jq -r 'select(.timestamp != null) | .timestamp' 2>/dev/null | tail -1 \
    | sed -E 's/\.[0-9]+Z$/Z/' | jq -Rr 'fromdateiso8601? // empty' 2>/dev/null || true)"
  [ -n "$last" ] || last="$(mtime "$f")"
  echo $(( $(date +%s) - last ))
}

agent_bin() {
  if [ -x "$HOME/.local/bin/claude" ]; then printf '%s\n' "$HOME/.local/bin/claude"; else command -v claude; fi
}

# 再開コマンド（Remote Control 付き）
agent_resume_cmd() {
  local name="$1" id="$2" bin
  bin="$(agent_bin)" || return 1
  printf '%s --remote-control %s --resume %s %s\n' "$(sq "$bin")" "$(sq "$name")" "$(sq "$id")" "$HANDOFF_AGENT_ARGS"
}

# 画面の状態: trust（信頼の確認）/ menu（選択肢の確認）/ ready（入力待ち）/ busy / gone
agent_screen_state() {
  local screen
  screen="$(tmux capture-pane -p -t "$1" 2>/dev/null)" || { echo gone; return; }
  if printf '%s' "$screen" | grep -qiE 'trust this folder|Do you trust'; then echo trust
  elif printf '%s' "$screen" | grep -q 'esc to interrupt'; then echo busy
  elif printf '%s' "$screen" | grep -qE '^[[:space:]]*❯ [0-9]+\.'; then echo menu
  elif printf '%s' "$screen" | grep -qE '^❯( |$)'; then echo ready
  else echo busy
  fi
}

agent_stop_keys() { tmux send-keys -t "$1" '/exit' Enter; }

# ---------------------------------------------------------------------------
# アプリ方式（compact で引き継ぐ）

# agent_compact_copy <cwd> <id> <指示>: 会話の写しに公式の compact をかけ、写しの ID を返す。元の会話は変えない
agent_compact_copy() {
  local cwd="$1" id="$2" prompt="$3" bin out new before f
  bin="$(agent_bin)" || return 1
  before="$(command ls "$(agent_session_dir "$cwd")" 2>/dev/null || true)"
  out="$(cd "$cwd" && "$bin" -p --resume "$id" --fork-session --output-format json "/compact $prompt" </dev/null)" || return 1
  new="$(printf '%s' "$out" | jq -r '.session_id // empty' 2>/dev/null || true)"
  if [ -z "$new" ] || [ "$new" = "$id" ] || [ ! -f "$(agent_transcript "$cwd" "$new")" ]; then
    # 出力から分からなければ、新しくできた会話記録を探す
    new=""
    for f in "$(agent_session_dir "$cwd")"/*.jsonl; do
      [ -f "$f" ] || continue
      case "
$before
" in *"
$(basename "$f")
"*) continue ;; esac
      new="$(basename "$f" .jsonl)"
    done
  fi
  [ -n "$new" ] || return 1
  printf '%s\n' "$new"
}

# agent_has_compact <会話記録>: compact の区切りがあるか
agent_has_compact() { grep -q '"subtype":"compact_boundary"' "$1"; }

# agent_after_compact <会話記録>: 最後の compact の区切りより後ろの user / assistant / attachment を、
# 並べ替えず、書き換えずに文字にして出す。区切りが無ければ 1 を返す。
# 前のセッションの環境を表す attachment（ツール・スキル・MCP の一覧、環境、モデル）は除く。
# 新しいセッションは開発機の環境で自分の一覧を持つため
agent_after_compact() {
  agent_has_compact "$1" || return 1
  jq -rn '
    def text_of:
      if type == "string" then .
      elif type == "array" then
        map(
          if .type == "text" then .text
          elif .type == "tool_use" then "[tool use: \(.name)] \(.input | tojson)"
          elif .type == "tool_result" then
            "[tool result] " + (if (.content | type) == "string" then .content
                               else ((.content // []) | map(.text? // empty) | join("\n")) end)
          elif .type == "image" then "[image]"
          else empty end
        ) | join("\n")
      else "" end;
    [inputs] as $r
    | ([$r | to_entries[] | select(.value.type == "system" and .value.subtype == "compact_boundary") | .key] | last) as $b
    | $r[($b + 1):][]
    | if .type == "user" or .type == "assistant" then
        (.message.content | text_of) as $t
        | select($t != "")
        | "### \(.type)\n\($t)\n"
      elif .type == "attachment" then
        select((.attachment.type // "") as $a
          | ["deferred_tools_delta", "agent_listing_delta", "skill_listing", "mcp_instructions_delta", "environment", "model"]
          | index($a) | not)
        | "### attachment (\(.attachment.type // "unknown"))\n\(.attachment | del(.type) | tojson)\n"
      else empty end
  ' "$1"
}

# agent_remove_session <cwd> <id>: 会話記録を消す（送った後の写しの後片付け）
agent_remove_session() {
  local d
  d="$(agent_session_dir "$1")"
  rm -f "$d/$2.jsonl"
  rm -rf "${d:?}/$2"
}
