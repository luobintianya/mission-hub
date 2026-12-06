# Mission Hub Plugin (v1.5.0)

将本机接入 `https://mission.tokenduct.com`（Mission Hub），提供 **项目工程规则自动加载** 与 **与 Vali 统一的 `/mission` 斜杠命令**，并可按需启用 **MCP 工具调用** 与 **本机集群节点（Node）自动接活**，支持 Antigravity / Claude / Codex(GPT) / ZCode / Vali / Custom CLI。

## 工程规则自动加载

每次会话启动（含 `/clear`、压缩后）时，插件按当前仓库的 git remote（或 `MISSION_PROJECT_ID`）向 Hub 查询所属项目，并把项目里配置的「工程规则」和「建议插件」注入会话。Hub 不可达、令牌缺失或仓库不属于任何项目时保持静默。

令牌放在 `~/.mission-hub/token` 或环境变量 `MISSION_TOKEN`（在 Hub 接入页签发）；Hub 地址默认 `https://mission.tokenduct.com`，可用 `MISSION_HUB_URL` 覆盖。可选的 `MISSION_ENGINE`（`vali` / `claude` / `zcode`）指定建议插件给出的安装命令，不设则由客户端自动识别。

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

## 按需启用：MCP 与节点桥接

安装插件只装上斜杠命令（skills）和工程规则自动加载，**不会**注册 MCP 服务，也不会让本机接活。需要时把 `node/mcp_config.json` 里的 `mission-hub` 段手动合并进客户端的 MCP 配置：`command` 填插件安装目录下 `bin/start.sh` 的绝对路径，其余按下面的示例。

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
