#!/usr/bin/env bash
# 開発機に、認証情報を使うコマンド（terraform・aws・runpodctl）を本人のフォルダ（~/.local）へ入れる。
# Mac と同じ版を、公式の配布元から取り、公開されているチェックサムで照合する。何度実行してもよい。
# 使い方: devbox-tools.sh <terraform の版> <runpodctl の版>
set -euo pipefail
TF_VER="$1"
RP_VER="$2"
BIN="$HOME/.local/bin"
mkdir -p "$BIN"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"

# terraform
if [ "$("$BIN/terraform" version 2>/dev/null | head -1)" != "Terraform v$TF_VER" ]; then
  z="terraform_${TF_VER}_linux_amd64.zip"
  curl -fsSLO "https://releases.hashicorp.com/terraform/$TF_VER/$z"
  curl -fsSLO "https://releases.hashicorp.com/terraform/$TF_VER/terraform_${TF_VER}_SHA256SUMS"
  grep " $z\$" "terraform_${TF_VER}_SHA256SUMS" | sha256sum -c -
  unzip -oq "$z" terraform && install -m 755 terraform "$BIN/terraform"
fi
echo "terraform: $("$BIN/terraform" version | head -1)"

# aws cli v2（公式の配布元。最新版）
if ! "$BIN/aws" --version >/dev/null 2>&1; then
  curl -fsSL -o awscliv2.zip https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip
  unzip -q awscliv2.zip
  ./aws/install -i "$HOME/.local/aws-cli" -b "$BIN" --update
fi
echo "aws: $("$BIN/aws" --version)"

# runpodctl
if ! "$BIN/runpodctl" version 2>/dev/null | grep -q "^runpodctl $RP_VER"; then
  base="https://github.com/runpod/runpodctl/releases/download/v$RP_VER"
  curl -fsSLO "$base/runpodctl-linux-amd64"
  curl -fsSLO "$base/checksums_${RP_VER}_sha256.txt"
  grep " runpodctl-linux-amd64\$" "checksums_${RP_VER}_sha256.txt" | sha256sum -c -
  install -m 755 runpodctl-linux-amd64 "$BIN/runpodctl"
fi
echo "runpodctl: $("$BIN/runpodctl" version 2>&1 | head -1)"
