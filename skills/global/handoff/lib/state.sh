# shellcheck shell=bash
# 持ち主の記録（マニフェスト）と、移動の依頼。
# マニフェスト: $HANDOFF_STATE_DIR/<project の / を %2F にしたもの>.json
# 転送時のハッシュ一覧: $HANDOFF_STATE_DIR/<project>.files.sha256
# 依頼（開発機側）: $HANDOFF_STATE_DIR/requests/<session id>.json

manifest_path() { printf '%s/%s.json\n' "$HANDOFF_STATE_DIR" "$(state_key "$1")"; }
hashes_path() { mkdir -p "$HANDOFF_STATE_DIR"; printf '%s/%s.files.sha256\n' "$HANDOFF_STATE_DIR" "$(state_key "$1")"; }
stats_path() { mkdir -p "$HANDOFF_STATE_DIR"; printf '%s/%s.files\n' "$HANDOFF_STATE_DIR" "$(state_key "$1")"; }

# dir から root に向かって遡り、マニフェストのある最初のプロジェクトを返す
manifest_of_dir() {
  local d="${1%/}" rel
  while :; do
    case "$d/" in "$HANDOFF_ROOT"/?*) ;; *) return 1 ;; esac
    rel="${d#"$HANDOFF_ROOT"/}"
    if [ -f "$(manifest_path "$rel")" ]; then printf '%s\n' "$rel"; return 0; fi
    d="$(dirname "$d")"
  done
}

# manifest_get <project> <field>。無ければ空
manifest_get() {
  local f
  f="$(manifest_path "$1")"
  [ -f "$f" ] || return 0
  jq -r --arg k "$2" '.[$k] // empty' "$f"
}

# manifest_set <project> <owner> <session_id> <session_name> <tmux> [<subdir>]
# subdir: セッションを始めた場所の、プロジェクトからの相対（例: /src。直下なら空）
manifest_set() {
  local f tmp
  mkdir -p "$HANDOFF_STATE_DIR"
  f="$(manifest_path "$1")"
  tmp="$f.tmp.$$"
  jq -n --arg project "$1" --arg owner "$2" --arg sid "$3" --arg name "$4" --arg tmux "$5" --arg sub "${6:-}" \
    --arg agent "$HANDOFF_AGENT" --arg at "$(now_iso)" \
    '{project: $project, owner: $owner, agent: $agent, session_id: $sid, session_name: $name, tmux: $tmux, subdir: $sub, moved_at: $at}' \
    > "$tmp"
  mv "$tmp" "$f"
}

# manifest_set_owner <project> <owner>。他の項目は残す
manifest_set_owner() {
  local f tmp
  f="$(manifest_path "$1")"
  [ -f "$f" ] || return 1
  tmp="$f.tmp.$$"
  jq --arg owner "$2" --arg at "$(now_iso)" '.owner = $owner | .moved_at = $at' "$f" > "$tmp"
  mv "$tmp" "$f"
}

# セッション名かプロジェクト名から、こちら側のマニフェストのプロジェクト名を探す
manifest_find() {
  local q="$1" f
  [ -d "$HANDOFF_STATE_DIR" ] || return 1
  for f in "$HANDOFF_STATE_DIR"/*.json; do
    [ -f "$f" ] || continue
    if jq -e --arg q "$q" '.project == $q or .session_name == $q or .session_id == $q' "$f" >/dev/null; then
      jq -r .project "$f"
      return 0
    fi
  done
  return 1
}

request_dir() { printf '%s/requests\n' "$HANDOFF_STATE_DIR"; }

# request_put <project> <session_id> <direction>
request_put() {
  local d f
  d="$(request_dir)"
  mkdir -p "$d"
  f="$d/$2.json"
  jq -n --arg project "$1" --arg sid "$2" --arg dir "$3" --arg at "$(now_iso)" \
    '{project: $project, session_id: $sid, direction: $dir, requested_at: $at, status: "pending"}' > "$f.tmp"
  mv "$f.tmp" "$f"
}

# 未処理の依頼を 1 行 1 件の JSON で出す
request_list_pending() {
  local d f
  d="$(request_dir)"
  [ -d "$d" ] || return 0
  for f in "$d"/*.json; do
    [ -f "$f" ] || continue
    jq -c 'select(.status == "pending")' "$f"
  done
}

# request_set_status <session_id> <status> <message>
request_set_status() {
  local f
  f="$(request_dir)/$1.json"
  [ -f "$f" ] || return 1
  jq --arg s "$2" --arg m "$3" --arg at "$(now_iso)" '.status = $s | .message = $m | .finished_at = $at' "$f" > "$f.tmp"
  mv "$f.tmp" "$f"
}
