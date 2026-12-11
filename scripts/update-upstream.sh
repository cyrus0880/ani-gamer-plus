#!/usr/bin/env bash
# 取得/更新上游 aniGamerPlus 原始碼到 aniGamerPlus-src/，並放入本專案的 Dockerfile
set -euo pipefail

UPSTREAM_REPO="${UPSTREAM_REPO:-miyouzi/aniGamerPlus}"
UPSTREAM_REF="${UPSTREAM_REF:-master}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEST="$ROOT/aniGamerPlus-src"

echo "==> 下載 $UPSTREAM_REPO ($UPSTREAM_REF) → $DEST"
rm -rf "$DEST"
mkdir -p "$DEST"
curl -fsSL "https://codeload.github.com/$UPSTREAM_REPO/tar.gz/refs/heads/$UPSTREAM_REF" \
  | tar xz -C "$DEST" --strip-components=1 2>/dev/null || \
  curl -fsSL "https://codeload.github.com/$UPSTREAM_REPO/tar.gz/refs/heads/$UPSTREAM_REF" \
  | tar xz -C "$DEST" --strip-components=1 --no-same-owner

cp "$ROOT/Dockerfile" "$DEST/Dockerfile"
cp "$ROOT/docker-entrypoint.sh" "$DEST/docker-entrypoint.sh"
echo "==> 完成：$(grep -oP 'version\s*=\s*["'"'"']\K[^"'"'"']+' "$DEST/aniGamerPlus.py" | head -1)"
