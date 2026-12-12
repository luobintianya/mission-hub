# Mission Hub Plugin (v1.6.2)

Codex 的 MCP 进程启动并登录后，自动使用主机名加 `-codex` 注册，按 Hub 缓存 ID 到 `~/.mission-hub/`，每分钟发送心跳，并在连接时和默认模型变化后同步 Codex 配置中的模型名（不含会话临时覆盖）。可在看板「编辑 Agent」或用 `/mission agent alias robinx-codex-agent` 改名，重启不覆盖。设置 `MISSION_AGENT_ID` 时使用指定身份，不自动新建。此模式不启动接单节点。

将本机接入 `https://mission.tokenduct.com`（Mission Hub），提供 **项目工程规则自动加载** 与 **`/project`（含 `fs`）、`/task`、`/worklog` 斜杠命令**，并可按需启用 **MCP 工具调用** 与 **本机集群节点（Node）自动接活**，支持 Antigravity / Claude / Codex(GPT) / ZCode / Vali / Custom CLI。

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

安装后在插件详情页选择「连接 Mission Hub」，或在会话中运行 `/mission setup`。

### Vali / Claude Code / ZCode

```bash
# Vali
vali plugin marketplace add luobintianya/mission-hub && vali plugin install mission-hub@mission-hub

# Claude Code
claude plugin marketplace add luobintianya/mission-hub && claude plugin install mission-hub@mission-hub

# ZCode
zcode plugins marketplace add luobintianya/mission-hub && zcode plugins install mission-hub@mission-hub
```

Claude Code 安装后在会话中运行 `/mission-hub:mission setup`。

### Codex

```bash
codex plugin marketplace add luobintianya/mission-hub
codex plugin add mission-hub@mission-hub
codex plugin list --marketplace mission-hub
```

安装后重启 Codex。若从当前源码仓库安装，可在 Mission 仓库根目录将第一条命令的源替换为 `./plugins/mission-hub`。插件只提供一个 `Mission` 技能入口，合并了账号认证与 Mission Hub MCP 工作流。

Codex 通过插件自带的本地 Go MCP 代理连接 Mission Hub。安装完成后，可在插件页面选择 **Setup** 检查账号并在需要时打开浏览器授权。也可在输入框键入 `$mission` 选择统一技能，再输入 `login`，完成浏览器授权后开启新会话。首次启用工程规则自动加载时，在 Codex 中审核并信任插件的 SessionStart Hook。

### 浏览器授权与自动续期

在对话中输入 `/mission login`（或在终端执行插件目录下的 `bash bin/start.sh auth login`，由 Go 客户端 `mission-agy-node` 驱动），本机会启动临时回环回调服务并自动打开浏览器完成 OAuth 2.1 + PKCE 授权，将 `access_token` 与 `refresh_token` 以 `0600` 权限保存到 `~/.mission-hub/credentials.json`：

```bash
bash ~/.gemini/config/plugins/mission-hub/bin/start.sh auth login
```

Antigravity、Claude Code 和 Codex 的插件 MCP 工具、会话启动 Hook、`/project sync` 与 `/project files` 共用同一台机器上的 Go 客户端凭据，在到期前或遇到 `401` 时自动续期，**全程无需手动复制粘贴 Token**。可通过 `bash bin/start.sh auth status` 查看登录状态，或 `bash bin/start.sh auth logout` 退出。

如需在无浏览器 / CI 环境使用静态令牌，仍可在 Mission Hub 的「MCP 与外部客户端接入」页面签发令牌后，写入 `~/.mission-hub/token`（或配置环境变量 `MISSION_TOKEN`）：

```bash
mkdir -p ~/.mission-hub && echo '<YOUR_MISSION_TOKEN>' > ~/.mission-hub/token
```

## 工程规则、项目 Skills 与插件自动加载

每次会话启动（含 `/clear`、压缩后）时，插件按以下优先级确定所属项目，将该项目专属的 **工程规则**、**项目 Skills** 与 **插件清单** 同步到工作区 `.mission-hub/synced/`（不修改仓库原有目录，且自动写入本机 `.git/info/exclude` 避免污染 `git status`），并注入当前会话：

1. 环境变量 `MISSION_PROJECT_ID`
2. 工作区级绑定：`<workspace>/.mission-hub/project.json`（通过 `/project bind` 写入）
3. 全局活跃项目：`~/.mission-hub/active-project.json`（通过 `/project use` / `/project switch` 写入）
4. 当前仓库的 `git remote` 自动匹配

不同项目之间的规则、Skill 与插件完全隔离：切换项目或更新配置时，插件会按内容哈希增量更新，并自动清理旧项目残留的 `.mission-hub/synced/skills/` 目录。也可随时手动执行 `/project sync` 触发同步。

会话启动时，Hub 不可达或仓库未匹配项目时保持静默。缺少凭据时提示运行 `/mission login`。

认证凭据按 `MISSION_TOKEN` 环境变量 → `~/.mission-hub/credentials.json`（`/mission login` OAuth 自动续期）→ `~/.mission-hub/token`（手动签发静态令牌）的优先级解析；Hub 地址默认 `https://mission.tokenduct.com`，可用 `MISSION_HUB_URL` 覆盖。可选的 `MISSION_ENGINE`（`antigravity` / `vali` / `claude` / `zcode` / `codex`）指定建议插件给出的安装命令，不设则由客户端自动识别。

## 支持的斜杠命令（输入框直接输入 `/` 触发）

- **`/mission`**：登录 Mission Hub、查看认证状态或退出，支持 `setup`、`login`、`auth status` 和 `auth logout`。
- **`/project`**：先从已有项目中选定工作项目，再执行分析、FS 拆解或项目文件操作；支持 `list` / `bind` / `use`（`switch`） / `status` / `unbind` / `analysis` / `modules` / `fs` / `files`。不创建项目；选定项目后使用 `/task create` 在该项目下创建任务
- **`/project modules`** 根据仓库、任务和 FS 梳理模块及其职责、代码路径与依赖。使用 `/project modules sync` 将差异合并到项目设置。
- **`/project fs`**：将 FS/需求文档绑定到项目或指定模块并拆解生成任务项（自动记录项目、模块归属与原文档精确行信息 `spec.sourceRefs`），支持 `bind` / `split` / `sync`（`update`） / `diff` / `status`，文档更新后自动比对决定新增、更新或仅刷新行号偏移
- **`/task`**：统一任务全生命周期命令（以 Taskboard 为主，兼容 Mission 调度），支持 `list` / `status` / `triage` / `create`（`start`） / `attach` / `claim`（`run`） / `loop`（循环持续处理上游任务） / `comment` / `advance` / `approve` / `decide` / `resume` / `cancel` / `replay` / `node status|start|stop`
- **`/worklog`**：整理并上报或查询 2 小时对齐的工时记录

## 双向同步项目文件夹

用 `/project bind` 绑定项目后，指定要同步的本地文件夹和可选的 Mission 项目内目录：

```text
/project files status --folder ./docs --prefix docs
/project files sync --folder ./docs --prefix docs
/project files pull --folder ./download --prefix docs --project <项目ID>
```

`push` 上传本地改动，`pull` 下载平台改动，`sync` 同步两端。插件保留子目录并根据内容哈希只传输差异。发现双方都修改的文件时，先保留两端。确认方向后可通过 `sync --prefer local` 或 `sync --prefer mission` 解决冲突。已同步文件的删除需要 `--delete`。下载目录应先创建。

同步只写入项目文档。要生成 Wiki 索引和图谱，请在 Mission 中打开该项目的「项目文档」，对所需文件选择「分享到项目知识库」。

文件同步由 Go 客户端执行，与工程规则同步共用 `/mission login` 的 OAuth 凭据和自动续期。在终端也可执行 `bash <插件目录>/bin/start.sh files sync --folder ./docs --prefix docs`。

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

### 方式一：插件内置 Go MCP（OAuth 2.1 免填 Token）

Antigravity 从 `mcp_config.json`、Claude Code 从 `.mcp.json`、Codex 从 `mcp.json` 启动本地 Go MCP。首次设置时浏览器会打开授权页，已有 Go OAuth 凭据时直接复用。安装阶段由各宿主加载插件，浏览器授权由首次设置发起。

如果仅单独配置 MCP 而不装插件，可在 `~/.gemini/config/mcp_config.json` 中写入：

```json
{
  "mcpServers": {
    "mission-hub": {
      "serverUrl": "https://mission.tokenduct.com/v1/mcp"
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
