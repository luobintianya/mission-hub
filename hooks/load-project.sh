#!/usr/bin/env bash
# SessionStart hook: asks Mission Hub which project the working directory belongs to and
# prints the project's engineering rules and suggested plugins, so every session opened in
# the repository starts with the same conventions. Silent when the Hub is unreachable or
# knows no project for this repository.
set -euo pipefail

# read_project_id_file 从本地项目绑定 JSON 文件（.mission-hub/project.json 或 ~/.mission-hub/active-project.json）
# 提取 projectId 字段，纯 POSIX sed 实现以兼容 macOS/Linux 且无额外依赖。
read_project_id_file() {
  local f="$1"
  [[ -r "$f" ]] || return 0
  sed -n 's/.*"projectId"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$f" | head -n 1
}

dir="${CLAUDE_PROJECT_DIR:-${ZCODE_PROJECT_DIR:-$PWD}}"
hub="${MISSION_HUB_URL:-https://mission.tokenduct.com}"
token="${MISSION_TOKEN:-}"
if [[ -z "$token" && -r "$HOME/.mission-hub/token" ]]; then
  token="$(tr -d '[:space:]' < "$HOME/.mission-hub/token")"
fi

# 项目解析优先级：
# 1. 环境变量 MISSION_PROJECT_ID
# 2. 工作区级绑定（/project bind 写入的 <dir>/.mission-hub/project.json）
# 3. 全局切换的活跃项目（/project use 写入的 ~/.mission-hub/active-project.json）
# 4. 当前仓库 git remote 自动匹配
project_id="${MISSION_PROJECT_ID:-}"
if [[ -z "$project_id" ]]; then
  project_id="$(read_project_id_file "$dir/.mission-hub/project.json")"
fi
if [[ -z "$project_id" ]]; then
  project_id="$(read_project_id_file "$HOME/.mission-hub/active-project.json")"
fi

params=()
if [[ -n "$project_id" ]]; then
  params+=(--data-urlencode "projectId=$project_id")
else
  while IFS= read -r name; do
    params+=(--data-urlencode "repo=$(git -C "$dir" remote get-url "$name" 2>/dev/null || true)")
  done < <(git -C "$dir" remote 2>/dev/null || true)
fi
if [[ ${#params[@]} -eq 0 ]]; then
  exit 0 # neither a project id nor a repository with remotes: nothing to look up
fi
if [[ -z "$token" ]]; then
  echo "Mission Hub 插件尚未配置令牌：在 $hub 的接入页签发令牌，写入 ~/.mission-hub/token 或环境变量 MISSION_TOKEN 后，本项目的工程规则会自动加载。"
  exit 0
fi

# The calling client only decides which install command the Hub writes for the suggested
# plugins. MISSION_ENGINE names it explicitly (cluster nodes do); otherwise it is read from
# what the client exports to its hooks. Vali with a directory marketplace or --plugin-dir
# gives no hint, so engine stays empty and the Hub lists every client's command instead.
engine="${MISSION_ENGINE:-}"
if [[ -z "$engine" ]]; then
  if [[ -n "${ZCODE_PLUGIN_ROOT:-}${ZCODE_PROJECT_DIR:-}" ]]; then
    engine="zcode"
  else
    case "${CLAUDE_PLUGIN_ROOT:-} ${CLAUDE_ENV_FILE:-}" in
      */.vali/*) engine="vali" ;;
      */.claude/*) engine="claude" ;;
    esac
  fi
fi

out="$(curl -sS --max-time 5 --get "${params[@]}" --data-urlencode "engine=$engine" \
  -H "Authorization: Bearer $token" "$hub/taskboard/api/v1/project-context" \
  -w '\n%{http_code}' 2>/dev/null || true)"
case "${out##*$'\n'}" in
  200) printf '%s\n' "${out%$'\n'*}" ;;
  401) echo "Mission Hub 令牌无效：在 $hub 的接入页重新签发并更新 ~/.mission-hub/token。" ;;
esac
exit 0
