#!/usr/bin/env bash
# 通用启动脚本：自动识别当前操作系统与 CPU 架构，定位对应平台的 mission-agy-node 二进制。
# 若插件目录中未内置该平台二进制，会自动从 MISSION_DOWNLOAD_BASE（默认 $MISSION_HUB_URL/downloads）下载并缓存。
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

if [[ "$#" == 1 && "$1" == "mcp" && "$SCRIPT_DIR" == "${CODEX_HOME:-$HOME/.codex}/plugins/cache/mission-hub/"* ]]; then
  set -- mcp codex
fi

if [[ -n "${MISSION_AUTH_BIN:-}" && -x "$MISSION_AUTH_BIN" ]]; then
  exec "$MISSION_AUTH_BIN" "$@"
fi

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

requires_plugin_runtime=0
case "${1:-}" in
  auth|files|project-hook|mcp|excerpt-hash) requires_plugin_runtime=1 ;;
esac

usable_bin() {
  [[ -x "$1" ]] || return 1
  [[ "$requires_plugin_runtime" == "0" || "$("$1" --plugin-runtime-version 2>/dev/null)" == "1" ]]
}

# 优先使用插件目录中随包附带的二进制；否则缓存到用户本地目录并按需下载。
if usable_bin "$LOCAL_BIN"; then
  exec "$LOCAL_BIN" "$@"
fi

CACHE_DIR="${HOME}/.cache/mission-agy-node"
CACHE_BIN="${CACHE_DIR}/${BIN_NAME}"
if ! usable_bin "$CACHE_BIN"; then
  path_bin="$(command -v mission-agy-node || true)"
  if usable_bin "$path_bin"; then
    exec "$path_bin" "$@"
  fi
  if [[ "${MISSION_NODE_LOCAL_ONLY:-}" == "1" ]]; then
    setup="/mission setup"
    case "${CLAUDE_PLUGIN_ROOT:-}" in
      */.claude/*) setup="/mission-hub:mission setup" ;;
    esac
    message="Mission Hub 需要本地 Go 客户端。运行 $setup 安装并授权。"
    case "${1:-}:${2:-}" in
      project-hook:codex)
        printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' "$message"
        ;;
      project-hook:antigravity)
        printf '{"injectSteps":[{"systemMessage":{"systemMessage":"%s"}}]}\n' "$message"
        ;;
      *)
        printf '%s\n' "$message"
        ;;
    esac
    exit 0
  fi
  mkdir -p "$CACHE_DIR"
  HUB_URL="${MISSION_HUB_URL:-https://mission.tokenduct.com}"
  BASE_URL="${MISSION_DOWNLOAD_BASE:-${HUB_URL%/}/downloads}"
  TMP_BIN="${CACHE_BIN}.tmp.$$"
  trap 'rm -f "$TMP_BIN"' EXIT
  curl -fsSL "${BASE_URL}/${BIN_NAME}" -o "$TMP_BIN"
  chmod +x "$TMP_BIN"
  if ! usable_bin "$TMP_BIN"; then
    echo "[mission-agy-node] the download does not support this plugin version" >&2
    exit 1
  fi
  mv "$TMP_BIN" "$CACHE_BIN"
  trap - EXIT
fi

exec "$CACHE_BIN" "$@"
