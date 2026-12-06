# Mission Hub Plugin (v1.4.0)

将本机接入 `https://mission.tokenduct.com`（Mission Hub），同时提供 **MCP 工具调用**、**与 Vali 统一的 `/mission` 斜杠命令** 与 **本机集群节点（Node）自动接活** 能力，支持 Antigravity / Claude / Codex(GPT) / ZCode / Vali / Custom CLI。

## 支持的斜杠命令（输入框直接输入 `/` 触发）

- **`/mission`**（与 Vali 完全对齐）：支持 `start` / `status` / `attach` / `approve` / `decide` / `resume` / `cancel` / `replay` / `triage` / `node status|start|stop`
- `/createproject`：创建并拆解新项目 / Mission（`/mission start` 快捷入口）
- `/startanalysis`：启动需求与代码库深度分析，输出技术方案并写入黑板
- `/claimtask`：认领并执行下一个可执行工作项，实时汇报进度并提交验收
- `/missionstatus`：查看活跃 Mission 进度、阻塞项与待拍板决策（`/mission status` 快捷入口）
- `/worklog`：整理并上报或查询 2 小时对齐的工时记录

## 支持的执行引擎（`MISSION_EXECUTOR`）

| `MISSION_EXECUTOR` | 说明 |
| :--- | :--- |
| `auto`（默认） | 自动探测：优先 Antigravity，其次 `MISSION_EXEC_CMD`、`claude`、`codex`、`zcode` |
| `antigravity` | 调用本机 Antigravity `ConversationService` 自动开新会话执行 |
| `claude` | 调用本机 `claude` CLI（Claude Code）非交互执行 |
| `codex` / `gpt` | 调用本机 `codex` CLI 执行 |
| `zcode` | 调用本机 `zcode` CLI 执行 |
| `custom` | 通过 `MISSION_EXEC_CMD` 自定义命令模板（支持 `{{model}}`、`{{title}}`，Prompt 走 stdin 与 `MISSION_TASK_PROMPT`） |

## 配置示例（`mcp_config.json`）

```json
{
  "mcpServers": {
    "mission-hub": {
      "command": "<PLUGIN_DIR>/bin/start.sh",
      "args": ["-mode", "bridge"],
      "env": {
        "MISSION_HUB_URL": "https://mission.tokenduct.com",
        "MISSION_TOKEN": "<YOUR_MISSION_TOKEN>",
        "MISSION_AGENT_ID": "<YOUR_AGENT_ID>",
        "MISSION_EXECUTOR": "auto",
        "MISSION_NODE_MAX_AGENTS": "2",
        "MISSION_DEFAULT_MODEL": "flash",
        "MISSION_NODE_CAPABILITIES": "antigravity,code,shell,mcp",
        "MISSION_LOG_FILE": "/tmp/mission-agy-node.log"
      }
    }
  }
}
```
