#!/usr/bin/env bats
# アプリ方式（compact で引き継ぐ）のテスト。開発機を同じ機械の別 HOME に見立て、
# claude コマンドは compact の結果を書く偽物に置き換える。
# 実行: bats handoff/test（リポジトリの直下から）

setup() {
  REPO="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
  H="$REPO/bin/handoff"
  T="$(mktemp -d)"
  export HOME="$T/machome"
  export HANDOFF_CONF=/dev/null
  export HANDOFF_SIDE=mac
  export HANDOFF_ROOT="$T/mac/project"
  export HANDOFF_REMOTE_HOST=local
  export HANDOFF_REMOTE_HOME="$T/devhome"
  export HANDOFF_REMOTE_ROOT="$T/dev/work"
  export HANDOFF_NO_START=1
  export HANDOFF_IDLE_SEC=0
  unset CLAUDE_CODE_SESSION_ID CLAUDE_CODE_ENTRYPOINT CLAUDE_CONFIG_DIR HANDOFF_STATE_DIR HANDOFF_VIA
  mkdir -p "$HOME" "$HANDOFF_REMOTE_HOME" "$HANDOFF_ROOT" "$HANDOFF_REMOTE_ROOT"

  P=app_proj
  SID=aaaaaaaa-2222-3333-4444-555555555555
  LD="$HANDOFF_ROOT/$P"
  RD="$HANDOFF_REMOTE_ROOT/$P"
  mkdir -p "$LD/src"
  echo 'print("hi")' > "$LD/src/main.py"
  echo 'SECRET=1' > "$LD/.env"
  SD="$HOME/.claude/projects/$(enc "$LD")"
  mkdir -p "$SD"
  {
    printf '{"type":"user","cwd":"%s","sessionId":"%s","message":{"role":"user","content":"BEFORE-COMPACT の話"}}\n' "$LD" "$SID"
    printf '{"type":"custom-title","customTitle":"アプリのセッション","sessionId":"%s"}\n' "$SID"
  } > "$SD/$SID.jsonl"
  fake_claude
}

teardown() { rm -rf "$T"; }

enc() { printf '%s' "$1" | perl -CS -pe 's/[^A-Za-z0-9]/-/g'; }

# 偽の claude。-p --resume ID --fork-session ... "/compact 指示" を受けて、写しに compact の結果を書く。
# FAKE_EXTRA が空でなければ、その行を写しの末尾に足す
fake_claude() {
  mkdir -p "$HOME/.local/bin"
  cat > "$HOME/.local/bin/claude" <<'EOF'
#!/usr/bin/env bash
id=""; prompt=""
while [ $# -gt 0 ]; do
  case "$1" in
    --resume) id="$2"; shift ;;
    -p|--fork-session) ;;
    --output-format) shift ;;
    *) prompt="$1" ;;
  esac
  shift
done
d="$HOME/.claude/projects/$(printf '%s' "$PWD" | perl -CS -pe 's/[^A-Za-z0-9]/-/g')"
new=bbbbbbbb-2222-3333-4444-555555555555
{
  cat "$d/$id.jsonl"
  echo '{"type":"system","subtype":"compact_boundary","content":"Conversation compacted"}'
  jq -cn --arg p "$prompt" '{type:"user",isCompactSummary:true,message:{role:"user",content:("SUMMARY-TEXT 指示=" + $p)}}'
  echo '{"type":"user","message":{"role":"user","content":[{"type":"text","text":"<local-command-stdout>Compacted</local-command-stdout>"}]}}'
  echo '{"type":"assistant","message":{"role":"assistant","content":[{"type":"thinking","thinking":"x"},{"type":"tool_use","name":"Read","input":{"file_path":"/a"}}]}}'
  echo '{"type":"attachment","attachment":{"type":"skill_listing","content":"MAC-SKILLS"}}'
  echo '{"type":"attachment","attachment":{"type":"compact_file_reference","filename":"/a/b.py"}}'
  echo '{"type":"cost-state","x":1}'
  [ -z "${FAKE_EXTRA:-}" ] || printf '%s\n' "$FAKE_EXTRA"
} > "$d/$new.jsonl"
printf '{"type":"result","session_id":"%s"}\n' "$new"
EOF
  chmod +x "$HOME/.local/bin/claude"
}

session_start_input() {
  jq -n --arg cwd "$1" --arg src "${2:-startup}" --arg sid "${3:-cccccccc-2222-3333-4444-555555555555}" \
    '{cwd: $cwd, source: $src, session_id: $sid, hook_event_name: "SessionStart"}'
}

on_devbox() { env HOME="$HANDOFF_REMOTE_HOME" HANDOFF_SIDE=devbox HANDOFF_ROOT="$HANDOFF_REMOTE_ROOT" "$@"; }

INBOX() { printf '%s/.local/state/workbench/handoff/inbox/%s\n' "$HANDOFF_REMOTE_HOME" "$1"; }

@test "push --via app sends the tree and a compacted copy, and leaves the original alone" {
  before="$(shasum "$SD/$SID.jsonl")"
  run "$H" push "$P" --via app
  [ "$status" -eq 0 ]
  [[ "$output" == *"open-session: host=local cwd=$RD"* ]] || false
  # 新しいセッションの名前と、どこから開けるかを知らせる（issue #4）
  [[ "$output" == *"session-title: アプリのセッション (devbox)"* ]] || false
  [[ "$output" == *"Where to find it: the desktop app's session list"* ]] || false
  [ -f "$RD/src/main.py" ]
  # 秘密情報も作業ツリーと一緒に送り、名前だけを示す。フォルダは本人だけが読める
  [ -f "$RD/.env" ]
  [[ "$output" == *"secrets sent with the project (1 files, names only):"* ]] || false
  [[ "$output" != *"SECRET=1"* ]] || false
  [ "$(stat -c %a "$RD" 2>/dev/null || stat -f %Lp "$RD")" = 700 ]
  [ -f "$(INBOX "$P")/transcript.jsonl" ]
  grep -q 'SUMMARY-TEXT' "$(INBOX "$P")/transcript.jsonl"
  [ "$(jq -r .source_session_id "$(INBOX "$P")/meta.json")" = "$SID" ]
  [ "$(jq -r .consumed_at "$(INBOX "$P")/meta.json")" = null ]
  # 元の会話は変わらず、Mac 側の写しは消える
  [ "$(shasum "$SD/$SID.jsonl")" = "$before" ]
  [ ! -e "$SD/bbbbbbbb-2222-3333-4444-555555555555.jsonl" ]
  # 開発機の会話記録の場所には何も置かない（アプリが新しいセッションを始める）
  [ ! -e "$HANDOFF_REMOTE_HOME/.claude/projects/$(enc "$RD")/$SID.jsonl" ]
  # 持ち主は両側とも devbox
  run "$H" status "$P"
  [ "$(printf '%s\n' "$output" | grep -c '"owner": "devbox"')" = 2 ]
}

@test "push --via app --dry-run makes no copy" {
  run "$H" push "$P" --via app --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"new session in the desktop app"* ]] || false
  [ ! -e "$SD/bbbbbbbb-2222-3333-4444-555555555555.jsonl" ]
  [ ! -e "$RD" ]
}

@test "push --via app stops on secret-like strings in the conversation" {
  export FAKE_EXTRA='{"type":"user","message":{"role":"user","content":"key AKIAABCDEFGHIJKLMNOP"}}'
  run "$H" push "$P" --via app
  [ "$status" -eq 1 ]
  [[ "$output" == *"secret-like strings found in the conversation (lines "* ]] || false
  [[ "$output" != *AKIAABCDEFGHIJKLMNOP* ]] || false
  [ ! -e "$RD" ]
  [ ! -e "$SD/bbbbbbbb-2222-3333-4444-555555555555.jsonl" ]
  run "$H" push "$P" --via app --allow-transcript-hits
  [ "$status" -eq 0 ]
}

# 会話記録にデスクトップアプリ（または CLI）の印を付ける
mark_origin() { printf '{"type":"user","entrypoint":"%s","cwd":"%s","sessionId":"%s","message":{"role":"user","content":"x"}}\n' "$1" "$LD" "$SID" >> "$SD/$SID.jsonl"; }

@test "push --self from a desktop app session picks the app way by itself" {
  mark_origin claude-desktop
  cd "$LD/src"
  CLAUDE_CODE_ENTRYPOINT=claude-desktop CLAUDE_CODE_SESSION_ID="$SID" run "$H" push --self --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"via:     app (a desktop app session)"* ]] || false
  [[ "$output" == *"new session in the desktop app"* ]] || false
  CLAUDE_CODE_ENTRYPOINT=claude-desktop CLAUDE_CODE_SESSION_ID="$SID" run "$H" push --self
  [ "$status" -eq 0 ]
  # 始めた場所（プロジェクトの最上位）で続ける
  [[ "$output" == *"open-session: host=local cwd=$RD"$'\n'* ]] || false
  [ -f "$(INBOX "$P")/transcript.jsonl" ]
  # tmux 方式のように会話記録を開発機の記録の場所へ写してはいない
  [ ! -e "$HANDOFF_REMOTE_HOME/.claude/projects/$(enc "$RD")/$SID.jsonl" ]
}

@test "the app way compacts in the folder the session was started in, after the session moved into a subfolder" {
  mark_origin claude-desktop
  printf '{"type":"user","cwd":"%s","sessionId":"%s","message":{"role":"user","content":"cd"}}\n' "$LD/src" "$SID" >> "$SD/$SID.jsonl"
  cd "$LD/src"
  CLAUDE_CODE_ENTRYPOINT=claude-desktop CLAUDE_CODE_SESSION_ID="$SID" run "$H" push --self
  [ "$status" -eq 0 ]
  # 移すのはプロジェクト全体（始めた場所）で、続けるのは cd した先
  [[ "$output" == *"project: $P"$'\n'* ]] || false
  [[ "$output" == *"open-session: host=local cwd=$RD/src"* ]] || false
  [ -f "$RD/.env" ]
  grep -q 'SUMMARY-TEXT' "$(INBOX "$P")/transcript.jsonl"
  [ "$(jq -r .subdir "$(INBOX "$P")/meta.json")" = /src ]
  [ ! -e "$SD/bbbbbbbb-2222-3333-4444-555555555555.jsonl" ]
}

@test "an explicit --via tmux wins over the desktop app default" {
  mark_origin claude-desktop
  cd "$LD"
  CLAUDE_CODE_ENTRYPOINT=claude-desktop CLAUDE_CODE_SESSION_ID="$SID" run "$H" push --self --via tmux --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"via:     tmux (given with --via or HANDOFF_VIA)"* ]] || false
  [[ "$output" == *"will not appear in the desktop app"* ]] || false
}

@test "a desktop app session moved from outside the app goes to tmux and says so" {
  mark_origin claude-desktop
  run "$H" push "$P" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"via:     tmux (a desktop app session, but handoff is not run from the desktop app"* ]] || false
  [[ "$output" == *"will not appear in the desktop app"* ]] || false
}

@test "a CLI session goes to tmux even when the desktop app moves it" {
  mark_origin claude-desktop
  mark_origin cli
  CLAUDE_CODE_ENTRYPOINT=claude-desktop run "$H" push "$P" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"via:     tmux (a CLI or tmux session)"* ]] || false
  [[ "$output" != *"will not appear in the desktop app"* ]] || false
}

@test "HANDOFF_VIA=auto is the default, and a bad --via is refused" {
  run "$H" push "$P" --via phone --dry-run
  [ "$status" -ne 0 ]
  [[ "$output" == *"--via must be auto, app or tmux"* ]] || false
}

@test "session-start loads only what follows the last compact, once, at startup" {
  "$H" push "$P" --via app
  # startup 以外では何もしない
  run bash -c "$(declare -f session_start_input); session_start_input '$RD' resume | env HOME='$HANDOFF_REMOTE_HOME' HANDOFF_SIDE=devbox HANDOFF_ROOT='$HANDOFF_REMOTE_ROOT' '$H' session-start"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  run bash -c "$(declare -f session_start_input); session_start_input '$RD/sub' | env HOME='$HANDOFF_REMOTE_HOME' HANDOFF_SIDE=devbox HANDOFF_ROOT='$HANDOFF_REMOTE_ROOT' '$H' session-start"
  [ "$status" -eq 0 ]
  ctx="$(printf '%s' "$output" | jq -r .hookSpecificOutput.additionalContext)"
  [ "$(printf '%s' "$output" | jq -r .hookSpecificOutput.hookEventName)" = SessionStart ]
  [[ "$ctx" == *"[handoff] This conversation continues"* ]] || false
  [[ "$ctx" == *"SUMMARY-TEXT"* ]] || false
  [[ "$ctx" == *"<local-command-stdout>Compacted</local-command-stdout>"* ]] || false
  [[ "$ctx" == *'[tool use: Read] {"file_path":"/a"}'* ]] || false
  [[ "$ctx" == *"compact_file_reference"* ]] || false
  [[ "$ctx" == *"$(INBOX "$P")/transcript.jsonl"* ]] || false
  [[ "$ctx" == *"$LD"*"$RD"* ]] || false
  [[ "$ctx" != *"BEFORE-COMPACT"* ]] || false
  [[ "$ctx" != *"MAC-SKILLS"* ]] || false
  [[ "$ctx" != *"cost-state"* ]] || false
  [ "$(jq -r .consumed_by "$(INBOX "$P")/meta.json")" = cccccccc-2222-3333-4444-555555555555 ]
  # 開発機のマニフェストは新しいセッションを指す
  [ "$(jq -r .session_id "$HANDOFF_REMOTE_HOME/.local/state/workbench/handoff/$P.json")" = cccccccc-2222-3333-4444-555555555555 ]
  # 二度目は何もしない
  run bash -c "$(declare -f session_start_input); session_start_input '$RD' | env HOME='$HANDOFF_REMOTE_HOME' HANDOFF_SIDE=devbox HANDOFF_ROOT='$HANDOFF_REMOTE_ROOT' '$H' session-start"
  [ -z "$output" ]
}

@test "session-start says so in one line when the copy has no compact" {
  "$H" push "$P" --via app
  f="$(INBOX "$P")/transcript.jsonl"
  grep -v compact_boundary "$f" > "$f.new" && mv "$f.new" "$f"
  run bash -c "$(declare -f session_start_input); session_start_input '$RD' | env HOME='$HANDOFF_REMOTE_HOME' HANDOFF_SIDE=devbox HANDOFF_ROOT='$HANDOFF_REMOTE_ROOT' '$H' session-start"
  ctx="$(printf '%s' "$output" | jq -r .hookSpecificOutput.additionalContext)"
  [[ "$ctx" == *"no compact summary was found"* ]] || false
  [[ "$ctx" == *"transcript.jsonl"* ]] || false
}

@test "session-start does nothing on the Mac or where there is no inbox" {
  run bash -c "$(declare -f session_start_input); session_start_input '$LD' | '$H' session-start"
  [ -z "$output" ]
  mkdir -p "$HANDOFF_REMOTE_ROOT/other"
  run bash -c "$(declare -f session_start_input); session_start_input '$HANDOFF_REMOTE_ROOT/other' | env HOME='$HANDOFF_REMOTE_HOME' HANDOFF_SIDE=devbox HANDOFF_ROOT='$HANDOFF_REMOTE_ROOT' '$H' session-start"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "the devbox session started from the inbox can be pulled back to the Mac" {
  "$H" push "$P" --via app
  NEW=cccccccc-2222-3333-4444-555555555555
  bash -c "$(declare -f session_start_input); session_start_input '$RD' startup $NEW | env HOME='$HANDOFF_REMOTE_HOME' HANDOFF_SIDE=devbox HANDOFF_ROOT='$HANDOFF_REMOTE_ROOT' '$H' session-start" >/dev/null
  # アプリの SSH セッションが開発機に書く会話記録
  rsd="$HANDOFF_REMOTE_HOME/.claude/projects/$(enc "$RD")"
  mkdir -p "$rsd"
  printf '{"type":"user","cwd":"%s","sessionId":"%s","message":"devbox work"}\n' "$RD" "$NEW" > "$rsd/$NEW.jsonl"
  echo 'changed on devbox' > "$RD/src/new.txt"
  run "$H" pull "$P"
  [ "$status" -eq 0 ]
  [ -f "$LD/src/new.txt" ]
  [ -f "$SD/$NEW.jsonl" ]
}

@test "install on the devbox adds the session-start hook once; the Mac gets none" {
  mkdir -p "$HOME/.claude"
  echo '{"x":1}' > "$HOME/.claude/settings.json"
  HANDOFF_CONF="$T/mac.conf" run "$H" install
  [ "$(jq '.hooks.SessionStart // [] | length' "$HOME/.claude/settings.json")" = 0 ]
  mkdir -p "$HANDOFF_REMOTE_HOME/.claude"
  echo '{"x":1}' > "$HANDOFF_REMOTE_HOME/.claude/settings.json"
  on_devbox env HANDOFF_CONF="$T/dev.conf" "$H" install >/dev/null
  on_devbox env HANDOFF_CONF="$T/dev.conf" "$H" install >/dev/null
  s="$HANDOFF_REMOTE_HOME/.claude/settings.json"
  [ "$(jq '[.hooks.SessionStart[].hooks[].command | select(contains("handoff session-start"))] | length' "$s")" = 1 ]
  [ "$(jq -r '.hooks.SessionStart[0].matcher' "$s")" = startup ]
  [ "$(jq '[.hooks.PreToolUse[].hooks[].command | select(contains("handoff guard"))] | length' "$s")" = 1 ]
  [ "$(jq -r .x "$s")" = 1 ]
}
