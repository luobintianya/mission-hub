# Mission Hub Plugin (v1.5.0)

将本机接入 `https://mission.tokenduct.com`（Mission Hub），提供 **项目工程规则自动加载** 与 **`/project`、`/task`、`/worklog` 斜杠命令**，并可按需启用 **MCP 工具调用** 与 **本机集群节点（Node）自动接活**，支持 Antigravity / Claude / Codex(GPT) / ZCode / Vali / Custom CLI。

## 安装插件

### Antigravity

推荐使用 `agy` CLI 从 Git 仓库直接安装：

```bash
agy plugin install https://github.com/luobintianya/mission-hub
```

若本机未安装 `agy` CLI，也可直接克隆到全局插件目录（热加载，无需重启）：

```bash
git clone https://github.com/luobintianya/mission-hub.git ~/.gemini/config/plugins/mission-hub
```

### Vali / Claude Code / ZCode

```bash
# Vali
vali plugin marketplace add luobintianya/mission-hub && vali plugin install mission-hub@mission-hub

# Claude Code
claude plugin marketplace add luobintianya/mission-hub && claude plugin install mission-hub@mission-hub

# ZCode
zcode plugins marketplace add luobintianya/mission-hub && zcode plugins install mission-hub@mission-hub
```

### 配置访问令牌

在 Mission Hub 的「MCP 与外部客户端接入」页面签发令牌后，写入 `~/.mission-hub/token`（或配置环境变量 `MISSION_TOKEN`）：

```bash
mkdir -p ~/.mission-hub && echo '<YOUR_MISSION_TOKEN>' > ~/.mission-hub/token
```

## 工程规则自动加载与项目绑定

每次会话启动（含 `/clear`、压缩后）时，插件按以下优先级确定所属项目，并把项目里配置的「工程规则」和「建议插件」注入会话：

1. 环境变量 `MISSION_PROJECT_ID`
2. 工作区级绑定：`<workspace>/.mission-hub/project.json`（通过 `/project bind` 写入）
3. 全局活跃项目：`~/.mission-hub/active-project.json`（通过 `/project use` / `/project switch` 写入）
4. 当前仓库的 `git remote` 自动匹配

Hub 不可达、令牌缺失或仓库不属于任何项目时保持静默。

令牌放在 `~/.mission-hub/token` 或环境变量 `MISSION_TOKEN`（在 Hub 接入页签发）；Hub 地址默认 `https://mission.tokenduct.com`，可用 `MISSION_HUB_URL` 覆盖。可选的 `MISSION_ENGINE`（`antigravity` / `vali` / `claude` / `zcode`）指定建议插件给出的安装命令，不设则由客户端自动识别。

## 支持的斜杠命令（输入框直接输入 `/` 触发）

- **`/project`**：绑定、切换项目、架构拆解分析及在项目下建任务，支持 `list` / `bind` / `use`（`switch`） / `status` / `unbind` / `analysis` / `create`
- **`/task`**：统一任务全生命周期命令（以 Taskboard 为主，兼容 Mission 调度），支持 `list` / `status` / `triage` / `create`（`start`） / `attach` / `claim`（`run`） / `loop`（循环持续处理上游任务） / `comment` / `advance` / `approve` / `decide` / `resume` / `cancel` / `replay` / `node status|start|stop`
- **`/worklog`**：整理并上报或查询 2 小时对齐的工时记录

## 支持的执行引擎（`MISSION_EXECUTOR`）

| `MISSION_EXECUTOR` | 说明 |
| :--- | :--- |
| `auto`（默认） | 自动探测：优先 Antigravity，其次 `MISSION_EXEC_CMD`、`claude`、`codex`、`zcode` |
| `antigravity` | 调用本机 Antigravity `ConversationService` 自动开新会话执行 |
| `claude` | 调用本机 `claude` CLI（Claude Code）非交互执行 |
| `codex` / `gpt` | 调用本机 `codex` CLI 执行 |
| `zcode` | 调用本机 `zcode` CLI 执行 |
| `custom` | 通过 `MISSION_EXEC_CMD` 自定义命令模板（支持 `{{model}}`、`{{title}}`，Prompt 走 stdin 与 `MISSION_TASK_PROMPT`） |

## MCP 接入与节点桥接

### 方式一：远程 Streamable HTTP MCP（OAuth 2.1 免填 Token，插件已内置）

插件根目录已自带免 Token 的 `mcp_config.json`（指向 `https://mission.tokenduct.com/v1/mcp`）。在 Antigravity 安装插件后，**无需手动编辑任何 JSON 文件**，打开 **Customizations → Installed → MCP Servers**（或插件详情页）点击 **Authenticate**，即可自动打开浏览器登录 Mission Hub 并完成授权。

如果仅单独配置 MCP 而不装插件，可在 `~/.gemini/config/mcp_config.json` 中写入：

```json
{
  "mcpServers": {
    "mission-hub": {
      "url": "https://mission.tokenduct.com/v1/mcp"
    }
  }
}
```

### 方式二：本机集群节点（Node）桥接

如果希望本机同时作为集群节点自动接活，可用 `node/mcp_config.json` 里的 `mission-hub` 段覆盖客户端的 MCP 配置：`command` 填插件安装目录下 `bin/start.sh` 的绝对路径，其余按下面的示例。

## 配置示例（`mcp_config.json`）

> `MISSION_AGENT_ID` 可省略，留空时会自动基于本机主机名生成稳定的默认 ID；如需自定义再显式配置。

```json
{
  "mcpServers": {
    "mission-hub": {
      "command": "<PLUGIN_DIR>/bin/start.sh",
      "args": ["-mode", "bridge"],
      "env": {
        "MISSION_HUB_URL": "https://mission.tokenduct.com",
        "MISSION_TOKEN": "<YOUR_MISSION_TOKEN>",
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
