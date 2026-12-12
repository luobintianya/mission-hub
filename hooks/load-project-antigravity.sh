#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
export MISSION_NODE_LOCAL_ONLY=1
exec bash "$root/bin/start.sh" project-hook antigravity "$@"
