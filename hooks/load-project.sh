#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
mode="context"
if [[ "${1:-}" == "codex" ]]; then
  mode="codex"
  shift
fi
if [[ "${MISSION_PLUGIN_LOCAL_ONLY:-1}" == "1" ]]; then
  export MISSION_NODE_LOCAL_ONLY=1
fi
exec bash "$root/bin/start.sh" project-hook "$mode" "$@"
