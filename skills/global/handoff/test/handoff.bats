#!/usr/bin/env bats
# handoff のテスト。開発機を同じ機械の別 HOME に見立てる（HANDOFF_REMOTE_HOST=local）。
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
  export HANDOFF_IDLE_TIMEOUT=5
  unset CLAUDE_CODE_SESSION_ID CLAUDE_CODE_ENTRYPOINT CLAUDE_CONFIG_DIR HANDOFF_STATE_DIR HANDOFF_VIA
  mkdir -p "$HOME" "$HANDOFF_REMOTE_HOME" "$HANDOFF_ROOT" "$HANDOFF_REMOTE_ROOT"

  P=my_proj
  SID=11111111-2222-3333-4444-555555555555
  LD="$HANDOFF_ROOT/$P"
  RD="$HANDOFF_REMOTE_ROOT/$P"
  mkdir -p "$LD/src" "$LD/.terraform" "$LD/node_modules/x"
  echo 'print("hi")' > "$LD/src/main.py"
  echo 'SECRET=1' > "$LD/.env"
  echo 'EXAMPLE=1' > "$LD/.env.example"
  echo '{}' > "$LD/prod.tfstate"
  echo 'x' > "$LD/.terraform/t"
  echo 'x' > "$LD/node_modules/x/i.js"
  echo 'placeholder sk-ant-xxxxx' > "$LD/README.md"
  make_transcript "$HOME" "$LD" "$SID" "テスト用セッション"
}

teardown() { rm -rf "$T"; }

enc() { printf '%s' "$1" | LC_ALL=C sed 's/[^A-Za-z0-9]/-/g'; }

# make_transcript <home> <cwd> <sid> <title>
make_transcript() {
  local d="$1/.claude/projects/$(enc "$2")"
  mkdir -p "$d/$3/subagents"
  printf '{"type":"user","cwd":"%s","sessionId":"%s","message":"hi"}\n' "$2" "$3" > "$d/$3.jsonl"
  printf '{"type":"custom-title","customTitle":"%s","sessionId":"%s"}\n' "$4" "$3" >> "$d/$3.jsonl"
  echo '{}' > "$d/$3/subagents/a.json"
}

# 開発機側で handoff を実行する
on_devbox() {
  (cd "$1" && shift && env HOME="$HANDOFF_REMOTE_HOME" HANDOFF_SIDE=devbox HANDOFF_ROOT="$HANDOFF_REMOTE_ROOT" "$@")
}

@test "cwd is encoded like Claude Code (one dash per character, Japanese included)" {
  run bash -c ". '$REPO/lib/common.sh'; . '$REPO/lib/agents/claude.sh'; agent_encode_cwd /data/work/03_carrier"
  [ "$output" = "-data-work-03-carrier" ]
  run bash -c ". '$REPO/lib/common.sh'; . '$REPO/lib/agents/claude.sh'; agent_encode_cwd /Users/u/project/99_temp/テスト用"
  [ "$output" = "-Users-u-project-99-temp-----" ]
}

@test "a folder below the top level is moved on its own" {
  N="$HANDOFF_ROOT/99_temp/test"
  mkdir -p "$N" "$HANDOFF_ROOT/99_temp/other"
  echo 'keep me on the mac' > "$HANDOFF_ROOT/99_temp/other/x.txt"
  echo 'nested' > "$N/a.txt"
  S3=33333333-2222-3333-4444-555555555555
  make_transcript "$HOME" "$N" "$S3" "入れ子のセッション"
  run "$H" push "入れ子のセッション"
  [ "$status" -eq 0 ]
  [[ "$output" == *"project: 99_temp/test"* ]] || false
  [ -f "$HANDOFF_REMOTE_ROOT/99_temp/test/a.txt" ]
  [ ! -e "$HANDOFF_REMOTE_ROOT/99_temp/other" ]
  [ -f "$HANDOFF_REMOTE_HOME/.claude/projects/$(enc "$HANDOFF_REMOTE_ROOT/99_temp/test")/$S3.jsonl" ]
  # 移した単位の下では、ガードが変更を止める
  run bash -c "$(declare -f guard_input); guard_input '$N/sub' Write | '$H' guard"
  [[ "$output" == *deny* ]] || false
  # 隣のフォルダは止めない
  run bash -c "$(declare -f guard_input); guard_input '$HANDOFF_ROOT/99_temp/other' Write | '$H' guard"
  [ -z "$output" ]
  echo 'changed' > "$HANDOFF_REMOTE_ROOT/99_temp/test/a.txt"
  run "$H" pull "99_temp/test"
  [ "$status" -eq 0 ]
  grep -q changed "$N/a.txt"
}

@test "a session inside a git repository moves the whole repository" {
  G="$HANDOFF_ROOT/repo"
  mkdir -p "$G/sub"
  git -C "$G" init -q
  echo 'top' > "$G/top.txt"
  S4=44444444-2222-3333-4444-555555555555
  make_transcript "$HOME" "$G/sub" "$S4" "サブフォルダのセッション"
  echo "{\"projects\":{\"$HANDOFF_REMOTE_ROOT/repo\":{\"hasTrustDialogAccepted\":true}}}" > "$HANDOFF_REMOTE_HOME/.claude.json"
  run "$H" push "サブフォルダのセッション"
  [ "$status" -eq 0 ]
  [[ "$output" == *"project: repo"* ]] || false
  [ -f "$HANDOFF_REMOTE_ROOT/repo/top.txt" ]
  [ -d "$HANDOFF_REMOTE_ROOT/repo/.git" ]
  [ -f "$HANDOFF_REMOTE_HOME/.claude/projects/$(enc "$HANDOFF_REMOTE_ROOT/repo/sub")/$S4.jsonl" ]
}

# 01_kaggle のように、git でないフォルダで開き、その中の git リポジトリへ cd したセッション
parent_with_repos() {
  K="$HANDOFF_ROOT/01_kaggle"
  mkdir -p "$K/gga/src" "$K/other" "$K/third"
  for r in gga other third; do git -C "$K/$r" init -q; echo 'S=1' > "$K/$r/.env"; done
  echo 'x' > "$K/gga/src/a.py"
  S5=55555555-2222-3333-4444-555555555555
  make_transcript "$HOME" "$K" "$S5" "親フォルダのセッション"
  echo "{\"projects\":{\"$HANDOFF_REMOTE_ROOT/01_kaggle/gga\":{\"hasTrustDialogAccepted\":true}}}" > "$HANDOFF_REMOTE_HOME/.claude.json"
}

@test "push --self finds the transcript of a session opened in a parent folder and moves only the repository it works in" {
  parent_with_repos
  # 作業中に gga へ cd した（記録の cwd が変わる）。会話記録は始めた場所 01_kaggle の名前のフォルダにある
  printf '{"type":"user","cwd":"%s","sessionId":"%s","message":"cd"}\n' "$K/gga" "$S5" >> "$HOME/.claude/projects/$(enc "$K")/$S5.jsonl"
  [ ! -e "$HOME/.claude/projects/$(enc "$K/gga")" ]
  cd "$K/gga"
  CLAUDE_CODE_SESSION_ID="$S5" run "$H" push --self
  [ "$status" -eq 0 ]
  [[ "$output" == *"project: 01_kaggle/gga"* ]] || false
  [[ "$output" == *"session: 親フォルダのセッション ($S5)"* ]] || false
  [ -f "$HANDOFF_REMOTE_ROOT/01_kaggle/gga/src/a.py" ]
  [ ! -e "$HANDOFF_REMOTE_ROOT/01_kaggle/other" ]
  [ ! -e "$HANDOFF_REMOTE_ROOT/01_kaggle/third" ]
  # 開発機ではリポジトリで再開するので、会話記録はその場所の名前のフォルダに置く
  [ -f "$HANDOFF_REMOTE_HOME/.claude/projects/$(enc "$HANDOFF_REMOTE_ROOT/01_kaggle/gga")/$S5.jsonl" ]
  [ -d "$HANDOFF_REMOTE_HOME/.claude/projects/$(enc "$HANDOFF_REMOTE_ROOT/01_kaggle/gga")/$S5/subagents" ]
}

@test "a session still in a parent folder of git repositories is not moved as a whole unless the folder is named" {
  parent_with_repos
  cd "$K"
  CLAUDE_CODE_SESSION_ID="$S5" run "$H" push --self
  [ "$status" -eq 1 ]
  [[ "$output" == *"not a git repository but holds git repositories: gga other third"* ]] || false
  [[ "$output" == *"handoff push 01_kaggle/<repository> --session $S5"* ]] || false
  [ ! -e "$HANDOFF_REMOTE_ROOT/01_kaggle" ]
  # 移すフォルダを名指しすれば、そのリポジトリだけを移せる
  run "$H" push 01_kaggle/gga --session "$S5"
  [ "$status" -eq 0 ]
  [[ "$output" == *"project: 01_kaggle/gga"* ]] || false
  [ -f "$HANDOFF_REMOTE_ROOT/01_kaggle/gga/src/a.py" ]
  [ ! -e "$HANDOFF_REMOTE_ROOT/01_kaggle/other" ]
  [ -f "$HANDOFF_REMOTE_HOME/.claude/projects/$(enc "$HANDOFF_REMOTE_ROOT/01_kaggle/gga")/$S5.jsonl" ]
}

@test "a Japanese folder name is handled" {
  J="$HANDOFF_ROOT/99_temp/テスト用"
  mkdir -p "$J"
  echo 'ja' > "$J/a.txt"
  S5=55555555-2222-3333-4444-555555555555
  d="$HOME/.claude/projects/-$(printf '%s' "${J#/}" | perl -CS -pe 's/[^A-Za-z0-9]/-/g')"
  mkdir -p "$d"
  printf '{"type":"user","cwd":"%s","sessionId":"%s"}\n{"type":"custom-title","customTitle":"日本語フォルダ","sessionId":"%s"}\n' "$J" "$S5" "$S5" > "$d/$S5.jsonl"
  run "$H" push "日本語フォルダ"
  [ "$status" -eq 0 ]
  [ -f "$HANDOFF_REMOTE_ROOT/99_temp/テスト用/a.txt" ]
  rd="$HANDOFF_REMOTE_HOME/.claude/projects/-$(printf '%s' "${HANDOFF_REMOTE_ROOT#/}/99_temp/テスト用" | perl -CS -pe 's/[^A-Za-z0-9]/-/g')"
  [ -f "$rd/$S5.jsonl" ]
}

@test "an empty folder can be moved there and back" {
  E="$HANDOFF_ROOT/empty"
  mkdir -p "$E"
  S7=77777777-2222-3333-4444-555555555555
  make_transcript "$HOME" "$E" "$S7" "空のフォルダ"
  run "$H" push "空のフォルダ"
  [ "$status" -eq 0 ]
  run "$H" pull empty --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" != *"secret-like"* ]] || false
  run "$H" pull empty
  [ "$status" -eq 0 ]
}

@test "a session opened in the root itself is refused" {
  S6=66666666-2222-3333-4444-555555555555
  make_transcript "$HOME" "$HANDOFF_ROOT" "$S6" "直下のセッション"
  run "$H" push "直下のセッション"
  [ "$status" -eq 1 ]
  [[ "$output" == *"cannot be moved"* ]] || false
}

@test "idle is judged by the last timestamped record, not by the file time" {
  f="$HOME/.claude/projects/$(enc "$LD")/$SID.jsonl"
  printf '{"type":"assistant","timestamp":"2020-01-01T00:00:00.000Z"}\n{"type":"bridge-session"}\n' >> "$f"
  touch "$f"
  HANDOFF_IDLE_SEC=3600 run "$H" push "$P" --dry-run
  [ "$status" -eq 0 ]
}

@test "push --dry-run reports and changes nothing" {
  run "$H" push "$P" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"session: テスト用セッション ($SID)"* ]] || false
  [[ "$output" == *"secrets sent with the project (2 files"* ]] || false
  [[ "$output" == *"  .env"* ]] || false
  [[ "$output" == *"  prod.tfstate"* ]] || false
  [[ "$output" != *".env.example"* ]] || false
  [[ "$output" == *"dry-run"* ]] || false
  [ ! -e "$RD" ]
  [ ! -e "$HOME/.local/state/workbench/handoff/$P.json" ]
}

@test "push copies the tree with secrets and data but without caches, and the transcript" {
  mkdir -p "$LD/data" "$LD/.venv/lib" "$LD/src/__pycache__" "$LD/.mypy_cache" "$LD/keys"
  echo '1,2' > "$LD/data/train.csv"
  echo x > "$LD/.venv/lib/a"
  echo x > "$LD/src/__pycache__/m.pyc"
  echo x > "$LD/.mypy_cache/c"
  echo 'private' > "$LD/keys/id_ed25519"
  echo 'region = "x"' > "$LD/dev.tfvars"
  run "$H" push "$P"
  [ "$status" -eq 0 ]
  [ -f "$RD/src/main.py" ]
  [ -f "$RD/.env.example" ]
  [ -f "$RD/.env" ]
  [ -f "$RD/prod.tfstate" ]
  [ -f "$RD/dev.tfvars" ]
  [ -f "$RD/data/train.csv" ]
  [ ! -e "$RD/.terraform" ]
  [ ! -e "$RD/node_modules" ]
  [ ! -e "$RD/.venv" ]
  [ ! -e "$RD/src/__pycache__" ]
  [ ! -e "$RD/.mypy_cache" ]
  [ ! -e "$RD/keys/id_ed25519" ]
  [ "$(stat -f %Lp "$RD" 2>/dev/null || stat -c %a "$RD")" = 700 ]
  rt="$HANDOFF_REMOTE_HOME/.claude/projects/$(enc "$RD")"
  [ -f "$rt/$SID.jsonl" ]
  [ -f "$rt/$SID/subagents/a.json" ]
  [ "$(jq -r .owner "$HOME/.local/state/workbench/handoff/$P.json")" = devbox ]
  [ "$(jq -r .owner "$HANDOFF_REMOTE_HOME/.local/state/workbench/handoff/$P.json")" = devbox ]
}

@test "push finds a session by its name" {
  run "$H" push "テスト用セッション" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"project: $P"* ]] || false
}

@test "push names files with secret-like strings without showing the values, and sends them" {
  printf 'a\nkey=AKIAABCDEFGHIJKLMNOP\n' > "$LD/src/conf.py"
  run "$H" push "$P"
  [ "$status" -eq 0 ]
  [[ "$output" == *"  src/conf.py"* ]] || false
  [[ "$output" != *"AKIAABCDEFGHIJKLMNOP"* ]] || false
  [[ "$output" != *"SECRET=1"* ]] || false
  [ -f "$RD/src/conf.py" ]
}

@test ".handoffignore keeps a file from being sent and listed" {
  printf 'key=AKIAABCDEFGHIJKLMNOP\n' > "$LD/local.cfg"
  echo 'local.cfg' > "$LD/.handoffignore"
  run "$H" push "$P"
  [ "$status" -eq 0 ]
  [[ "$output" != *"local.cfg"* ]] || false
  [ ! -e "$RD/local.cfg" ]
}

@test ".handoffallow keeps a file with dummy keys out of the secrets list" {
  mkdir -p "$LD/tests"
  printf 'key=AKIAABCDEFGHIJKLMNOP\n' > "$LD/tests/fake.py"
  printf '# dummy keys\ntests/*.py\n' > "$LD/.handoffallow"
  run "$H" push "$P"
  [ "$status" -eq 0 ]
  [[ "$output" != *"fake.py"* ]] || false
  [ -f "$RD/tests/fake.py" ]
  printf 'key=AKIAABCDEFGHIJKLMNOP\n' > "$RD/real.cfg"
  run "$H" pull "$P"
  [ "$status" -eq 0 ]
  [[ "$output" == *"  real.cfg"* ]] || false
  [[ "$output" != *"fake.py"* ]] || false
}

@test "push refuses a session that is still active" {
  HANDOFF_IDLE_SEC=3600 run "$H" push "$P"
  [ "$status" -eq 1 ]
  [[ "$output" == *"was active"* ]] || false
}

@test "push --self uses the current session and skips the idle check" {
  cd "$LD/src"
  CLAUDE_CODE_SESSION_ID="$SID" HANDOFF_IDLE_SEC=3600 run "$H" push --self
  [ "$status" -eq 0 ]
  [ -f "$RD/src/main.py" ]
}

@test "a second push is refused while the devbox owns the project" {
  "$H" push "$P"
  run "$H" push "$P"
  [ "$status" -eq 1 ]
  [[ "$output" == *"owned by 'devbox'"* ]] || false
}

@test "pull brings back changes and the transcript and returns ownership" {
  "$H" push "$P"
  echo 'print("changed on devbox")' > "$RD/src/main.py"
  echo '{"type":"assistant"}' >> "$HANDOFF_REMOTE_HOME/.claude/projects/$(enc "$RD")/$SID.jsonl"
  run "$H" pull "$P"
  [ "$status" -eq 0 ]
  grep -q 'changed on devbox' "$LD/src/main.py"
  grep -q '"assistant"' "$HOME/.claude/projects/$(enc "$LD")/$SID.jsonl"
  [ "$(jq -r .owner "$HOME/.local/state/workbench/handoff/$P.json")" = mac ]
  [ "$(jq -r .owner "$HANDOFF_REMOTE_HOME/.local/state/workbench/handoff/$P.json")" = mac ]
  # キャッシュは手元に残ったまま
  [ -f "$LD/node_modules/x/i.js" ]
}

@test "pull stops on a conflict and --force backs up the Mac copy" {
  "$H" push "$P"
  echo 'edited on mac' > "$LD/src/main.py"
  run "$H" pull "$P"
  [ "$status" -eq 1 ]
  [[ "$output" == *"CONFLICT"* ]] || false
  [[ "$output" == *"src/main.py"* ]] || false
  grep -q 'edited on mac' "$LD/src/main.py"
  run "$H" pull "$P" --force
  [ "$status" -eq 0 ]
  grep -q 'print("hi")' "$LD/src/main.py"
  grep -rq 'edited on mac' "$HOME/.local/state/workbench/handoff/backup/"
}

@test "pull brings back secrets changed on the devbox and names them" {
  "$H" push "$P"
  echo 'SECRET=changed' > "$RD/.env"
  printf 'token=ghp_abcdefghijklmnopqrstuvwxyz0123456789\n' > "$RD/token.txt"
  run "$H" pull "$P"
  [ "$status" -eq 0 ]
  [[ "$output" == *"  token.txt"* ]] || false
  [[ "$output" != *"ghp_abc"* ]] || false
  grep -q 'SECRET=changed' "$LD/.env"
  [ -f "$LD/token.txt" ]
  [ "$(jq -r .owner "$HOME/.local/state/workbench/handoff/$P.json")" = mac ]
}

@test "deletions are mirrored both ways and the deleted files are kept aside" {
  echo 'old' > "$LD/src/old.py"
  "$H" push "$P"
  rm "$LD/src/old.py"
  # Mac で消したものを、次の push で開発機からも消す（一度戻してから）
  run "$H" pull "$P" --force
  [ "$status" -eq 0 ]
  [ -f "$LD/src/old.py" ]
  rm "$LD/src/old.py"
  run "$H" push "$P"
  [ "$status" -eq 0 ]
  [[ "$output" == *"removed on the devbox: 1 files"* ]] || false
  [ ! -e "$RD/src/old.py" ]
  ls "$HANDOFF_REMOTE_HOME"/.local/state/workbench/handoff/trash/*/src/old.py
  # 開発機で消したものは、pull で Mac からも消す。キャッシュは消さない
  rm "$RD/README.md"
  run "$H" pull "$P"
  [ "$status" -eq 0 ]
  [[ "$output" == *"removed on the Mac: 1 files"* ]] || false
  [ ! -e "$LD/README.md" ]
  ls "$HOME"/.local/state/workbench/handoff/trash/*/README.md
  [ -f "$LD/node_modules/x/i.js" ]
  [ -f "$LD/.terraform/t" ]
}

@test "a large push needs --large" {
  HANDOFF_LARGE_BYTES=10 run "$H" push "$P"
  [ "$status" -eq 1 ]
  [[ "$output" == *"LARGE"* ]] || false
  [ ! -e "$RD/src" ]
  HANDOFF_LARGE_BYTES=10 run "$H" push "$P" --large
  [ "$status" -eq 0 ]
  [ -f "$RD/src/main.py" ]
}

@test "_prepare rebuilds caches only when a lock file changed" {
  mkdir -p "$T/bin" "$LD/backend"
  printf '#!/bin/sh\necho "uv $*" >> "%s"\nmkdir -p .venv\n' "$T/calls" > "$T/bin/uv"
  chmod +x "$T/bin/uv"
  echo 'v1' > "$LD/backend/uv.lock"
  PATH="$T/bin:$PATH" run "$H" _prepare "$P"
  [ "$status" -eq 0 ]
  [[ "$output" == *"prepare: ok backend/uv.lock"* ]] || false
  [[ "$output" == *"prepare: skipped package-lock.json"* || "$output" != *"package-lock"* ]] || false
  [[ "$output" == *"prepare: done"* ]] || false
  [ "$(grep -c 'uv sync --frozen' "$T/calls")" = 1 ]
  PATH="$T/bin:$PATH" run "$H" _prepare "$P"
  [[ "$output" == *"prepare: unchanged backend/uv.lock"* ]] || false
  [ "$(grep -c 'uv sync' "$T/calls")" = 1 ]
  echo 'v2' > "$LD/backend/uv.lock"
  PATH="$T/bin:$PATH" run "$H" _prepare "$P"
  [ "$(grep -c 'uv sync' "$T/calls")" = 2 ]
}

@test "a push recorded by the earlier version (SHA-256) is still checked for conflicts" {
  "$H" push "$P"
  f="$HOME/.local/state/workbench/handoff/$P"
  mv "$f.files" /dev/null 2>/dev/null || rm -f "$f.files"
  (cd "$LD" && find . -type f ! -path './node_modules/*' ! -path './.terraform/*' | sed 's|^\./||' | LC_ALL=C sort | while read -r x; do shasum -a 256 "$x"; done | sort -k2) > "$f.files.sha256"
  run "$H" pull "$P"
  [ "$status" -eq 0 ]
}

@test "a request from the devbox is picked up by watch --once" {
  "$H" push "$P"
  echo 'from devbox' > "$RD/new.txt"
  run on_devbox "$RD" env CLAUDE_CODE_SESSION_ID="$SID" "$H" request pull --self
  [ "$status" -eq 0 ]
  [ "$(jq -r .owner "$HANDOFF_REMOTE_HOME/.local/state/workbench/handoff/$P.json")" = moving ]
  run "$H" watch --once
  [ "$status" -eq 0 ]
  [ -f "$LD/new.txt" ]
  [ "$(jq -r .status "$HANDOFF_REMOTE_HOME/.local/state/workbench/handoff/requests/$SID.json")" = done ]
  [ "$(jq -r .owner "$HOME/.local/state/workbench/handoff/$P.json")" = mac ]
}

@test "a session started on the devbox can be requested and pulled" {
  P2=dev_only
  S2=99999999-2222-3333-4444-555555555555
  mkdir -p "$HANDOFF_REMOTE_ROOT/$P2"
  echo 'made on devbox' > "$HANDOFF_REMOTE_ROOT/$P2/a.txt"
  make_transcript "$HANDOFF_REMOTE_HOME" "$HANDOFF_REMOTE_ROOT/$P2" "$S2" "開発機のセッション"
  run on_devbox "$HANDOFF_REMOTE_ROOT/$P2" env CLAUDE_CODE_SESSION_ID="$S2" "$H" request pull --self
  [ "$status" -eq 0 ]
  run "$H" watch --once
  [ "$status" -eq 0 ]
  [ -f "$HANDOFF_ROOT/$P2/a.txt" ]
  [ -f "$HOME/.claude/projects/$(enc "$HANDOFF_ROOT/$P2")/$S2.jsonl" ]
}

guard_input() {
  jq -n --arg cwd "$1" --arg tool "$2" --arg cmd "${3:-}" '{cwd: $cwd, tool_name: $tool, tool_input: {command: $cmd}}'
}

@test "guard blocks edits on the side that no longer owns the project" {
  "$H" push "$P"
  run bash -c "$(declare -f guard_input); guard_input '$LD/src' Edit | '$H' guard"
  [ "$status" -eq 0 ]
  [[ "$output" == *'"permissionDecision": "deny"'* ]] || false
  run bash -c "$(declare -f guard_input); guard_input '$LD' Bash 'rm -rf src' | '$H' guard"
  [[ "$output" == *deny* ]] || false
  run bash -c "$(declare -f guard_input); guard_input '$LD' Bash 'handoff status' | '$H' guard"
  [ -z "$output" ]
  run bash -c "$(declare -f guard_input); guard_input '$LD' Read | '$H' guard"
  [ -z "$output" ]
}

@test "guard allows edits where there is no record or this side owns it" {
  run bash -c "$(declare -f guard_input); guard_input '$LD' Edit | '$H' guard"
  [ -z "$output" ]
  "$H" push "$P"
  run bash -c "$(declare -f guard_input); guard_input '$RD' Edit | env HOME='$HANDOFF_REMOTE_HOME' HANDOFF_SIDE=devbox HANDOFF_ROOT='$HANDOFF_REMOTE_ROOT' '$H' guard"
  [ -z "$output" ]
}

@test "install adds the guard hook once and keeps other settings" {
  mkdir -p "$HOME/.claude"
  echo '{"hooks":{"PostToolUse":[{"matcher":"Edit","hooks":[{"type":"command","command":"other"}]}]},"x":1}' > "$HOME/.claude/settings.json"
  mkdir -p "$HOME/.config/workbench"
  HANDOFF_CONF="$HOME/.config/workbench/handoff.conf" run "$H" install
  [ "$status" -eq 0 ]
  HANDOFF_CONF="$HOME/.config/workbench/handoff.conf" run "$H" install
  s="$HOME/.claude/settings.json"
  [ "$(jq '[.hooks.PreToolUse[].hooks[].command | select(contains("handoff guard"))] | length' "$s")" = 1 ]
  [ "$(jq -r '.hooks.PostToolUse[0].hooks[0].command' "$s")" = other ]
  [ "$(jq -r .x "$s")" = 1 ]
  [ -L "$HOME/.local/bin/handoff" ]
}

@test "trust --check reports each side, and push stops before moving when the devbox has not trusted a git project" {
  git -C "$LD" init -q
  echo "{\"projects\":{\"$LD\":{\"hasTrustDialogAccepted\":true}}}" > "$HOME/.claude.json"
  run "$H" trust "$P" --check
  [ "$status" -eq 0 ]
  [[ "$output" == *"$P: mac=trusted devbox=untrusted"* ]] || false
  run "$H" push "$P" --dry-run
  [[ "$output" == *"has not trusted $P"* ]] || false
  [[ "$output" == *"handoff setup"* ]] || false
  run "$H" push "$P"
  [ "$status" -ne 0 ]
  [ ! -e "$RD" ]
  echo "{\"projects\":{\"$RD\":{\"hasTrustDialogAccepted\":true}}}" > "$HANDOFF_REMOTE_HOME/.claude.json"
  run "$H" trust "$P" --check
  [[ "$output" == *"devbox=trusted"* ]] || false
  run "$H" push "$P" --dry-run
  [[ "$output" != *"has not trusted"* ]] || false
}

@test "trust is not needed for a folder that is not a git repository" {
  run "$H" trust "$P" --check
  [[ "$output" == *"mac=not-needed devbox=not-needed"* ]] || false
}

@test "trust without a terminal only tells the user what to run" {
  git -C "$LD" init -q
  run "$H" trust "$P" < /dev/null
  [ "$status" -eq 0 ]
  [[ "$output" == *"ACTION NEEDED"* ]] || false
}

@test "creds copies only the listed home credentials and makes them private on the devbox" {
  mkdir -p "$HOME/.aws" "$HOME/.runpod" "$HOME/.ssh"
  echo 'k' > "$HOME/.aws/credentials"; chmod 644 "$HOME/.aws/credentials"
  echo 'r' > "$HOME/.runpod/config.toml"
  echo 'ssh' > "$HOME/.ssh/id_ed25519"
  run env PATH="/usr/bin:/bin" "$H" creds --no-tools
  [ "$status" -eq 0 ]
  [[ "$output" == *"./.aws/credentials"* ]] || false
  [[ "$output" != *"k"$'\n'* ]] || false
  [ -f "$HANDOFF_REMOTE_HOME/.aws/credentials" ]
  [ -f "$HANDOFF_REMOTE_HOME/.runpod/config.toml" ]
  [ ! -e "$HANDOFF_REMOTE_HOME/.ssh" ]
  [ "$(stat -f %Lp "$HANDOFF_REMOTE_HOME/.aws/credentials" 2>/dev/null || stat -c %a "$HANDOFF_REMOTE_HOME/.aws/credentials")" = 600 ]
}

@test "setup --check lists what is missing at once, and reports ready once it is done" {
  git -C "$LD" init -q
  run "$H" setup --check
  [ "$status" -ne 0 ]
  [[ "$output" == *"permission rules for handoff are missing on the Mac"* ]] || false
  [[ "$output" == *"mac has not trusted $P"* ]] || false
  [[ "$output" == *"devbox has not trusted $P"* ]] || false
  run "$H" setup < /dev/null
  [[ "$output" == *"ACTION NEEDED"* ]] || false
  "$H" _allow
  [ "$(jq -r '.permissions.allow | any(. == "Bash(handoff push:*)")' "$HOME/.claude/settings.json")" = true ]
  echo "{\"projects\":{\"$LD\":{\"hasTrustDialogAccepted\":true}}}" > "$HOME/.claude.json"
  echo "{\"projects\":{\"$RD\":{\"hasTrustDialogAccepted\":true}}}" > "$HANDOFF_REMOTE_HOME/.claude.json"
  run "$H" setup --check
  [ "$status" -eq 0 ]
  [[ "$output" == *"ready"* ]] || false
}

@test ".handoffallow in a subfolder applies to that subfolder only, with paths relative to it" {
  mkdir -p "$LD/tool/test" "$LD/other"
  printf 'key=AKIAABCDEFGHIJKLMNOP\n' > "$LD/tool/test/fake.bats"
  printf 'key=AKIAABCDEFGHIJKLMNOP\n' > "$LD/other/fake.bats"
  printf 'test/*.bats\n' > "$LD/tool/.handoffallow"
  run "$H" push "$P" --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" != *"tool/test/fake.bats"* ]] || false
  [[ "$output" == *"other/fake.bats"* ]] || false
}

@test "allowlist add writes to the nearest .handoffallow, and remove takes it out" {
  mkdir -p "$LD/tool/test" "$LD/docs"
  printf 'key=AKIAABCDEFGHIJKLMNOP\n' > "$LD/tool/test/a.bats"
  printf 'key=AKIAABCDEFGHIJKLMNOP\n' > "$LD/docs/b.md"
  printf '# mine\n' > "$LD/tool/.handoffallow"
  cd "$LD"
  run "$H" allowlist add tool/test/a.bats docs/b.md
  [ "$status" -eq 0 ]
  [ "$(grep -vc '^#' tool/.handoffallow)" = 1 ]
  grep -qx 'test/a.bats' tool/.handoffallow
  grep -qx 'docs/b.md' .handoffallow
  run "$H" allowlist add tool/test/a.bats
  [[ "$output" == *"already allowed"* ]] || false
  run "$H" allowlist show
  [[ "$output" == *"allow file: tool/.handoffallow"* ]] || false
  [[ "${output#*still listed}" != *docs/b.md* ]] || false
  [[ "$output" != *AKIAABCDEFGHIJKLMNOP* ]] || false
  run "$H" allowlist remove docs/b.md
  [ "$status" -eq 0 ]
  ! grep -qx 'docs/b.md' .handoffallow
  run "$H" allowlist show
  [[ "$output" == *"still listed as secrets"*"docs/b.md"* ]] || false
  # --in で置き場所を決める
  run "$H" allowlist add tool/test/a.bats --in tool/test
  grep -qx 'a.bats' tool/test/.handoffallow
}

@test "allowlist refuses changes on the side that does not own the project" {
  "$H" push "$P"
  mkdir -p "$LD/x"; echo k > "$LD/x/f"
  cd "$LD"
  run "$H" allowlist add x/f
  [ "$status" -ne 0 ]
  [[ "$output" == *"owned by 'devbox'"* ]] || false
}
