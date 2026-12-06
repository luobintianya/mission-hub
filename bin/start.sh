#!/usr/bin/env bash
# 通用启动脚本：自动识别当前操作系统与 CPU 架构，定位对应平台的 mission-agy-node 二进制。
# 若插件目录中未内置该平台二进制，会自动从 MISSION_DOWNLOAD_BASE（默认 $MISSION_HUB_URL/downloads）下载并缓存。
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
case "$OS" in
  darwin|linux) ;;
  mingw*|msys*|cygwin*) OS="windows" ;;
  *)
    echo "[mission-agy-node] unsupported OS: $OS" >&2
    exit 1
    ;;
esac

ARCH="$(uname -m)"
case "$ARCH" in
  x86_64|amd64) ARCH="amd64" ;;
  arm64|aarch64) ARCH="arm64" ;;
  *)
    echo "[mission-agy-node] unsupported arch: $ARCH" >&2
    exit 1
    ;;
esac

EXT=""
if [[ "$OS" == "windows" ]]; then
  EXT=".exe"
fi

BIN_NAME="mission-agy-node-${OS}-${ARCH}${EXT}"
LOCAL_BIN="${SCRIPT_DIR}/${BIN_NAME}"

# 优先使用插件目录中随包附带的二进制；否则缓存到用户本地目录并按需下载。
if [[ -x "$LOCAL_BIN" ]]; then
  exec "$LOCAL_BIN" "$@"
fi

CACHE_DIR="${HOME}/.cache/mission-agy-node"
CACHE_BIN="${CACHE_DIR}/${BIN_NAME}"
if [[ ! -x "$CACHE_BIN" ]]; then
  mkdir -p "$CACHE_DIR"
  HUB_URL="${MISSION_HUB_URL:-https://mission.tokenduct.com}"
  BASE_URL="${MISSION_DOWNLOAD_BASE:-${HUB_URL%/}/downloads}"
  TMP_BIN="${CACHE_BIN}.tmp.$$"
  curl -fsSL "${BASE_URL}/${BIN_NAME}" -o "$TMP_BIN"
  chmod +x "$TMP_BIN"
  mv "$TMP_BIN" "$CACHE_BIN"
fi

exec "$CACHE_BIN" "$@"
