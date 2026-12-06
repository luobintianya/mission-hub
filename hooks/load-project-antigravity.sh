#!/usr/bin/env bash
# Antigravity SessionStart hook 适配脚本：
# Antigravity 执行插件 hook 时，进程工作目录为插件根目录，并通过 stdin JSON 传入会话工作区
# 路径（cwd / workspacePaths），且要求 stdout 返回 {"injectSteps":[{"systemMessage":{"systemMessage":...}}]}。
# 本脚本负责解析 stdin、调用通用的 load-project.sh，并将纯文本结果封装为 Antigravity JSON 协议。
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# read_workspace_dir 从 Antigravity stdin JSON 中提取工作区路径。
# 优先读取 cwd，其次回退到 workspacePaths[0]；若无 python3 或解析失败则返回空字符串。
read_workspace_dir() {
  local payload="$1"
  [[ -n "$payload" ]] || return 0
  if command -v python3 >/dev/null 2>&1; then
    python3 -c '
import json, sys
try:
    data = json.loads(sys.argv[1])
except Exception:
    sys.exit(0)
cwd = data.get("cwd") or ""
if not cwd:
    ws = data.get("workspacePaths") or []
    if isinstance(ws, list) and ws:
        cwd = ws[0] or ""
if isinstance(cwd, str):
    sys.stdout.write(cwd)
' "$payload" 2>/dev/null || true
  fi
}

# emit_antigravity_json 将纯文本工程规则封装为 Antigravity SessionStart 输出协议。
# 文本为空时输出空对象 {}，避免向会话注入空系统消息。
emit_antigravity_json() {
  local msg="$1"
  if [[ -z "$msg" ]]; then
    printf '{}\n'
    return 0
  fi
  if command -v python3 >/dev/null 2>&1; then
    python3 -c '
import json, sys
print(json.dumps({
    "injectSteps": [
        {"systemMessage": {"systemMessage": sys.argv[1]}}
    ]
}, ensure_ascii=False))
' "$msg"
  else
    # 极端环境缺少 python3 时的安全兜底：不破坏 JSON 协议
    printf '{}\n'
  fi
}

stdin_payload=""
if [[ ! -t 0 ]]; then
  stdin_payload="$(cat)"
fi

workspace_dir="$(read_workspace_dir "$stdin_payload")"
if [[ -z "$workspace_dir" ]]; then
  workspace_dir="$PWD"
fi

# 复用通用 load-project.sh，显式传入工作区目录并将默认 engine 标记为 antigravity
out="$(CLAUDE_PROJECT_DIR="$workspace_dir" \
  MISSION_ENGINE="${MISSION_ENGINE:-antigravity}" \
  bash "$SCRIPT_DIR/load-project.sh" 2>/dev/null || true)"

emit_antigravity_json "$out"
exit 0
