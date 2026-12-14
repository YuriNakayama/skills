# shellcheck shell=bash
# 作業ツリーの同期、送る秘密情報の一覧、キャッシュの作り直し。
# 除外は必ず配列で rsync に渡す（変数を引用せずに渡すと zsh では分割されず、除外が効かない）。

# 送らないもの。作り直せるキャッシュと、プロジェクトの実行に要らない SSH の秘密鍵。
# 秘密情報（.env、tfstate など）と作業データは送る（移した先で Mac と同じ作業を続けるため）
HANDOFF_EXCLUDES=(
  --exclude='.DS_Store'
  --exclude='node_modules/'
  --exclude='.venv/'
  --exclude='__pycache__/'
  --exclude='.mypy_cache/'
  --exclude='.ruff_cache/'
  --exclude='.pytest_cache/'
  --exclude='.ipynb_checkpoints/'
  --exclude='.next/'
  --exclude='.terraform/'
  --exclude='id_rsa*'
  --exclude='id_ecdsa*'
  --exclude='id_ed25519*'
)

# 名前で分かる秘密情報（basename の glob）。*.example は除く
HANDOFF_SECRET_NAMES='.env .env.* *.tfstate *.tfstate.* *.tfvars backend.hcl *.pem *.p12 *.key kaggle.json .netrc credentials.json'

# 秘密情報らしい文字列。値は表示せず、ファイル名だけを示す
HANDOFF_SECRET_PATTERNS=(
  -e 'AKIA[0-9A-Z]{16}'
  -e 'ASIA[0-9A-Z]{16}'
  -e 'aws_secret_access_key'
  -e 'tskey-[A-Za-z0-9-]{10,}'
  -e 'sk-ant-[A-Za-z0-9_-]{20,}'
  -e 'gh[pousr]_[A-Za-z0-9]{30,}'
  -e 'github_pat_[A-Za-z0-9_]{20,}'
  -e 'xox[abpr]-[A-Za-z0-9-]{10,}'
  -e '-----BEGIN [A-Z ]*PRIVATE KEY-----'
)

HANDOFF_LARGE_BYTES="${HANDOFF_LARGE_BYTES:-1073741824}"   # これを超える転送は --large が要る

# プロジェクトの .handoffignore を足した除外の一覧を、配列 EX に入れる
build_excludes() {
  local dir="$1"
  EX=("${HANDOFF_EXCLUDES[@]}")
  if [ -f "$dir/.handoffignore" ]; then EX+=(--exclude-from="$dir/.handoffignore"); fi
}

# 転送の対象になるファイルを、相対パスで 1 行ずつ出す
list_files() {
  local dir="$1" tmp line
  build_excludes "$dir"
  tmp="$(mktemp -d)"
  rsync -an -v "${EX[@]}" "$dir/" "$tmp/" 2>/dev/null | while IFS= read -r line; do
    if [ -n "$line" ] && [ -f "$dir/$line" ] && [ ! -L "$dir/$line" ]; then printf '%s\n' "$line"; fi
  done
  rmdir "$tmp"
}

# 標準入力のパスのうち、名前で秘密情報と分かるものを出す
secret_names() {
  local f base pat
  set -f  # パターンの一覧を、ファイル名に展開させない
  while IFS= read -r f; do
    base="${f##*/}"
    case "$base" in *.example) continue ;; esac
    for pat in $HANDOFF_SECRET_NAMES; do
      # shellcheck disable=SC2254
      case "$base" in $pat) printf '%s\n' "$f"; break ;; esac
    done
  done
  set +f
}

# 送る秘密情報のファイル名を出す（名前で分かるものと、中身の走査で当たったもの）。値は出さない
# .handoffallow に書いたファイルは出さない
secret_files() {
  local dir="$1" files out
  files="$(cd "$dir" && list_files "$dir" | { grep -v '^\.git/' || true; })"
  [ -n "$files" ] || return 0
  out="$(printf '%s\n' "$files" | secret_names)"
  out="$out
$(cd "$dir" && printf '%s\n' "$files" | tr '\n' '\0' | { xargs -0 grep -lIE "${HANDOFF_SECRET_PATTERNS[@]}" 2>/dev/null || true; })"
  out="$(printf '%s\n' "$out" | filter_allowed "$dir" "$(printf '%s\n' "$files" | allow_files)")"
  printf '%s\n' "$out" | { grep -v '^$' || true; } | LC_ALL=C sort -u
}

# 標準入力のパスのうち、.handoffallow を出す（どの深さのフォルダに置いてもよい）
allow_files() { { grep -E '(^|/)\.handoffallow$' || true; } | LC_ALL=C sort; }

# filter_allowed <dir> <.handoffallow の一覧>: 標準入力のパス（dir からの相対）のうち、
# .handoffallow に書いたパス（glob 可）に当たるものを除く。テストのダミー鍵や、走査パターンの定義など。
# パターンは、その .handoffallow を置いたフォルダからの相対パスで書く。置いたフォルダより下のファイルにだけ効く
filter_allowed() {
  local dir="$1" allows="$2" file a adir rel pat ok
  while IFS= read -r file; do
    [ -n "$file" ] || continue
    ok=0
    while IFS= read -r a; do
      [ -n "$a" ] && [ -f "$dir/$a" ] || continue
      adir="$(dirname "$a")"
      if [ "$adir" = . ]; then rel="$file"
      else case "$file" in "$adir"/*) rel="${file#"$adir"/}" ;; *) continue ;; esac; fi
      while IFS= read -r pat; do
        case "$pat" in ''|'#'*) continue ;; esac
        # shellcheck disable=SC2254
        case "$rel" in $pat) ok=1; break ;; esac
      done < "$dir/$a"
      [ "$ok" = 1 ] && break
    done <<EOF
$allows
EOF
    [ "$ok" = 1 ] || printf '%s\n' "$file"
  done
}

# 転送対象の「大きさ 更新時刻 パス」の一覧（パスで整列）。衝突の検出と大きさの集計に使う
file_stats() {
  local dir="$1" fmt
  if stat -c '%s' / >/dev/null 2>&1; then fmt=(-c '%s %Y %n'); else fmt=(-f '%z %m %N'); fi
  (cd "$dir" && list_files "$dir" | tr '\n' '\0' | { xargs -0 stat "${fmt[@]}" 2>/dev/null || true; } \
    | LC_ALL=C sort -k3)
}

# 以前の版の記録（SHA-256）と比べるときに使う
hash_tree() {
  local dir="$1"
  (cd "$dir" && list_files "$dir" | tr '\n' '\0' | { xargs -0 "${SHA256_CMD[@]}" 2>/dev/null || true; } | sort -k2)
}

# 合計バイト数
tree_bytes() { file_stats "$1" | awk '{s += $1} END {printf "%d\n", s}'; }

# ファイル数と合計バイト数
tree_summary() {
  file_stats "$1" | awk '{n++; s += $1} END {printf "%d files, %d bytes (%.1f MB)\n", n, s, s / 1048576}'
}

# 人が読む大きさ
human_bytes() { awk -v b="$1" 'BEGIN {printf "%.1f GB\n", b / 1073741824}'; }

# src/ を dst/ へ写す。上書きするファイルは backup へ退避する。
# 削除は rsync に任せず trash_missing で行う（macOS の openrsync は --backup と --delete を一緒に使うと削除しない）
sync_tree() {
  local src="$1" dst="$2" backup="$3"
  build_excludes "$src"
  rsync -a --backup --backup-dir="$backup" "${EX[@]}" "$src/" "$dst/"
}

# 相手側の src/ を、こちらの dst/ へ写す。除外は相手側の .handoffignore も含める
sync_tree_from_remote() {
  local rsrc="$1" dst="$2" backup="$3" ignore
  EX=("${HANDOFF_EXCLUDES[@]}")
  ignore="$(mktemp)"
  remote "cat $(sq "$rsrc/.handoffignore") 2>/dev/null" > "$ignore" || true
  [ -s "$ignore" ] && EX+=(--exclude-from="$ignore")
  mkdir -p "$dst"
  rsync -a --backup --backup-dir="$backup" "${EX[@]}" "$(rpath "$rsrc")/" "$dst/"
  rm -f "$ignore"
}

# 一覧 a に無く b にだけあるパス（どちらも整列済みのファイル）
only_in_second() { LC_ALL=C comm -13 "$1" "$2"; }

# 標準入力のパス（dir からの相対）を backup へ移す。.. を含むものや絶対パスは無視する
trash_paths() {
  local dir="$1" backup="$2" f n=0
  while IFS= read -r f; do
    case "$f" in ''|/*|..|../*|*/../*|*/..) continue ;; esac
    [ -f "$dir/$f" ] || [ -L "$dir/$f" ] || continue
    mkdir -p "$backup/$(dirname "$f")"
    mv "$dir/$f" "$backup/$f"
    n=$((n + 1))
  done
  echo "$n"
}

# ---------------------------------------------------------------------------
# キャッシュの作り直し

# prepare_tree <dir> <key>: ロックファイルが前回から変わっていれば、依存関係を入れ直す
prepare_tree() {
  local dir="$1" key="$2" pdir lock rel d h mark target cmd
  pdir="$HANDOFF_STATE_DIR/prepared/$key"
  mkdir -p "$pdir"
  export PATH="$HOME/.local/bin:$PATH"
  echo "prepare: start $(now_iso) $dir"
  while IFS= read -r lock; do
    [ -n "$lock" ] || continue
    rel="${lock#"$dir"/}"
    d="$(dirname "$lock")"
    case "${lock##*/}" in
      uv.lock) target="$d/.venv"; cmd="uv sync --frozen" ;;
      package-lock.json) target="$d/node_modules"; cmd="npm ci" ;;
      pnpm-lock.yaml) target="$d/node_modules"; cmd="pnpm install --frozen-lockfile" ;;
      yarn.lock) target="$d/node_modules"; cmd="yarn install --frozen-lockfile" ;;
      *) continue ;;
    esac
    h="$("${SHA256_CMD[@]}" "$lock" | awk '{print $1}')"
    mark="$pdir/$(state_key "$rel").sha256"
    if [ -d "$target" ] && [ -f "$mark" ] && [ "$(cat "$mark")" = "$h" ]; then
      echo "prepare: unchanged $rel"; continue
    fi
    if ! command -v "${cmd%% *}" >/dev/null 2>&1; then
      echo "prepare: skipped $rel (${cmd%% *} not found)"; continue
    fi
    echo "prepare: $cmd in ${d#"$dir"}"
    # shellcheck disable=SC2086
    if (cd "$d" && $cmd </dev/null); then
      printf '%s\n' "$h" > "$mark"
      echo "prepare: ok $rel"
    else
      echo "prepare: FAILED $rel ($cmd)"
    fi
  done <<EOF
$(find "$dir" -maxdepth 3 \( -name node_modules -o -name .venv -o -name .git \) -prune -o -type f \
    \( -name uv.lock -o -name package-lock.json -o -name pnpm-lock.yaml -o -name yarn.lock \) -print 2>/dev/null | LC_ALL=C sort)
EOF
  echo "prepare: done $(now_iso)"
}
