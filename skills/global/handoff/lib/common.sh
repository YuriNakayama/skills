# shellcheck shell=bash
# 共通: 設定、ログ、こちら側と相手側でのコマンド実行。
# macOS 標準の bash 3.2 でも動くように書く（連想配列・mapfile は使わない）。

HANDOFF_CONF="${HANDOFF_CONF:-$HOME/.config/workbench/handoff.conf}"
# shellcheck source=/dev/null
[ -f "$HANDOFF_CONF" ] && . "$HANDOFF_CONF"

# こちら側の呼び名。mac か devbox
if [ -z "${HANDOFF_SIDE:-}" ]; then
  if [ "$(uname -s)" = Darwin ]; then HANDOFF_SIDE=mac; else HANDOFF_SIDE=devbox; fi
fi
if [ "$HANDOFF_SIDE" = mac ]; then
  HANDOFF_ROOT="${HANDOFF_ROOT:-$HOME/project}"
else
  HANDOFF_ROOT="${HANDOFF_ROOT:-/data/work}"
fi
HANDOFF_REMOTE_HOST="${HANDOFF_REMOTE_HOST:-}"          # ~/.ssh/config の Host 名（Mac 側だけで使う）
HANDOFF_REMOTE_ROOT="${HANDOFF_REMOTE_ROOT:-/data/work}"
HANDOFF_REMOTE_BIN="${HANDOFF_REMOTE_BIN:-\$HOME/.local/bin/handoff}"
HANDOFF_AGENT="${HANDOFF_AGENT:-claude}"
HANDOFF_AGENT_ARGS="${HANDOFF_AGENT_ARGS:-}"             # 再開時に足す引数（例: --permission-mode auto）
HANDOFF_STATE_DIR="${HANDOFF_STATE_DIR:-$HOME/.local/state/workbench/handoff}"
HANDOFF_IDLE_SEC="${HANDOFF_IDLE_SEC:-30}"               # 会話記録がこの秒数更新されなければ止まっているとみなす
HANDOFF_IDLE_TIMEOUT="${HANDOFF_IDLE_TIMEOUT:-600}"      # 止まるのを待つ上限（秒）
HANDOFF_START_TIMEOUT="${HANDOFF_START_TIMEOUT:-180}"     # 再開したエージェントの起動を待つ上限（秒）
HANDOFF_WATCH_INTERVAL="${HANDOFF_WATCH_INTERVAL:-30}"
HANDOFF_NO_START="${HANDOFF_NO_START:-}"                 # 1 なら再開しない（テスト用）
# テスト用: 相手側を同じ機械の別 HOME に見立てる。HANDOFF_REMOTE_HOST=local と組で使う
HANDOFF_REMOTE_HOME="${HANDOFF_REMOTE_HOME:-}"

# どのシェルでも読める形（単一引用符）で引用する。日本語もそのまま通す
sq() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

die() { printf 'handoff: %s\n' "$*" >&2; exit 1; }
log() { printf '%s\n' "$*" >&2; }

now_iso() { date -u +%Y-%m-%dT%H:%M:%SZ; }

mtime() { if stat -c %Y "$1" >/dev/null 2>&1; then stat -c %Y "$1"; else stat -f %m "$1"; fi; }

# shellcheck disable=SC2034  # workspace.sh で使う
if command -v sha256sum >/dev/null 2>&1; then SHA256_CMD=(sha256sum); else SHA256_CMD=(shasum -a 256); fi

# 移す単位（以下「プロジェクト」）は、root からの相対パスで表す（例: 03_carrier、99_temp/test）。
# 日本語は使えるが、空白や、シェル・rsync で意味を持つ文字は使えない
check_project_name() {
  case "/$1/" in
    //|*/../*|*/./*|///*) die "invalid project path: '$1'" ;;
  esac
  if printf '%s' "$1" | LC_ALL=C grep -q '[[:space:][:cntrl:]'"'"'"\\$`*?:;|&<>(){}[]'; then
    die "project path must not contain spaces or any of '\"\\$\`*?:;|&<>(){}[]: '$1'"
  fi
}

# dir を含む「移す単位」を、root からの相対パスで返す。
# git リポジトリの中ならリポジトリの最上位、そうでなければ dir そのもの。root 自体は移せない
unit_of_dir() {
  local dir="${1%/}" root="$HANDOFF_ROOT" top
  case "$dir/" in
    "$root"/?*) ;;
    *) return 1 ;;
  esac
  top="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null || true)"
  if [ -n "$top" ]; then
    # git は実体のパスを返すので、root も実体のパスにして比べる
    local proot
    proot="$(cd "$root" 2>/dev/null && pwd -P)"
    case "$top/" in
      "$root"/?*) dir="$top" ;;
      "$proot"/?*) dir="$root/${top#"$proot"/}" ;;
    esac
  fi
  printf '%s\n' "${dir#"$root"/}"
}

# 絶対パスか root からの相対パスを、root からの相対パスにする（無ければ失敗）
rel_of_path() {
  local p="${1%/}"
  case "$p" in
    "$HANDOFF_ROOT"/?*) p="${p#"$HANDOFF_ROOT"/}" ;;
    /*) return 1 ;;
  esac
  [ -n "$p" ] && [ -d "$HANDOFF_ROOT/$p" ] || return 1
  printf '%s\n' "$p"
}

# 英数字以外を 1 文字ずつ置き換える（日本語も 1 文字が 1 つ）
char_subst() { printf '%s' "$1" | perl -CS -pe "s/[^A-Za-z0-9$2]/$3/g"; }

tmux_name() { char_subst "$1" '_-' '_'; }

# マニフェストなどのファイル名に使う形（/ を %2F に）
state_key() { printf '%s' "$1" | sed 's|/|%2F|g'; }

need_remote() {
  [ "$HANDOFF_SIDE" = mac ] || die "this command runs on the Mac (this side is $HANDOFF_SIDE)"
  [ -n "$HANDOFF_REMOTE_HOST" ] || die "HANDOFF_REMOTE_HOST is not set (see $HANDOFF_CONF)"
}

# 相手側でコマンドを実行する。相手側の handoff は devbox として動かす
remote() {
  local cmd
  cmd="export HANDOFF_SIDE=devbox HANDOFF_ROOT=$(sq "$HANDOFF_REMOTE_ROOT"); $1"
  if [ "$HANDOFF_REMOTE_HOST" = local ]; then
    env HOME="$HANDOFF_REMOTE_HOME" HANDOFF_CONF=/dev/null HANDOFF_STATE_DIR= bash -c "$cmd"
  else
    ssh -o BatchMode=yes "$HANDOFF_REMOTE_HOST" "bash -lc $(sq "$cmd")"
  fi
}

# 相手側の handoff を呼ぶ。引数はそれぞれ引用して渡す
remote_handoff() {
  local args="" a
  for a in "$@"; do args="$args $(sq "$a")"; done
  if [ "$HANDOFF_REMOTE_HOST" = local ]; then
    remote "HANDOFF_NO_START=$(sq "$HANDOFF_NO_START") $(sq "$HANDOFF_BIN")$args"
  else
    remote "$HANDOFF_REMOTE_BIN$args"
  fi
}

remote_home() {
  if [ -z "${_REMOTE_HOME:-}" ]; then
    _REMOTE_HOME="$(remote 'printf %s "$HOME"')" || die "cannot reach $HANDOFF_REMOTE_HOST"
  fi
  printf '%s\n' "$_REMOTE_HOME"
}

# rsync の相手側パス表記
rpath() {
  if [ "$HANDOFF_REMOTE_HOST" = local ]; then printf '%s\n' "$1"; else printf '%s:%s\n' "$HANDOFF_REMOTE_HOST" "$1"; fi
}
