---
name: mission
description: Set up and sign in to Mission Hub, manage authentication, then use its MCP tools to register agents, plan and execute missions, report progress and worklogs, and collaborate through notes. Use for /mission setup, /mission login, /mission auth status, and /mission-hub:mission in Claude Code.
---

# Mission Hub — 账户认证与 MCP 工作流

认证适用于整个 Mission Hub，执行前无需选择项目或调用 MCP 工具。以下命令使用本技能所属插件内的 `bin/start.sh`。执行时使用脚本的绝对路径。在 Claude Code 中使用宿主展开后的 `${CLAUDE_PLUGIN_ROOT}/bin/start.sh` 路径。

| 会话命令 | 本地命令 |
| --- | --- |
| `/mission agent alias <别名>`（Codex） | `bash <插件目录>/bin/start.sh agent alias "<别名>"` |
| `/mission setup` | 先运行 `bash <插件目录>/bin/start.sh auth status`，未登录时运行 `auth login` |
| `/mission login [--no-browser]` | `bash <插件目录>/bin/start.sh auth login [--no-browser]` |
| `/mission auth status` | `bash <插件目录>/bin/start.sh auth status` |
| `/mission auth logout` | `bash <插件目录>/bin/start.sh auth logout` |

Claude Code 使用 `/mission-hub:mission setup` 或 `/mission-hub:mission login`。Antigravity 使用 `/mission setup` 或 `/mission login`。

从 Codex 插件页面的 Setup 启动本技能，或用户明确请求 `setup` 时，先运行 `auth status`。已登录时直接报告设置完成；明确显示未登录时运行 `auth login`。如果状态检查因其他错误失败，报告错误，避免重复打开浏览器。

登录通过浏览器完成 OAuth 授权。终端输出授权链接时，将链接交给用户在本机浏览器打开，并等待登录进程结束。只在进程退出成功后报告登录完成。如果 MCP 在登录前已连接失败，完成授权后开启新会话，让 MCP 重新连接。

## Mission Hub MCP 工作流

This skill guides you through creating, planning, claiming, executing tasks,
and recording worklogs (工时) on **Mission Hub**
(`https://mission.tokenduct.com/v1/mcp`) using the bundled `mission-hub` MCP
server.

### 1. Agent Identity & Heartbeat

Codex 插件自动注册、复用 ID 并每分钟发送心跳，无需手动注册。修改本机别名时，使用上述 alias 命令，将别名作为单个安全引用的参数传入。网页与插件共用显示名。以下手动步骤仅用于未自动管理身份的客户端。

1. **Register once per agent identity**: Call `mission_register_agent` with:
   - `name`: follow the `<hostname>-<tool>` convention using the machine/Mac name plus the agent type (`antigravity`, `claude`, `gpt`, `vali`, or `custom`), e.g. `"MacBook-Pro-3-antigravity"`, `"MacBook-Pro-claude"`, `"MacBook-Pro-gpt"`, `"MacBook-Pro-vali"`
   - `tool`: `"antigravity"` (or the matching client type: `claude`, `gpt`, `vali`, `custom`)
   - `role`: initial role hint (`orchestrator`, `coder`, `tester`, `reviewer`, `researcher`, `integrator`, or `all`). The server-configured role in Mission Hub takes precedence once registered.
2. **Persist and reuse `agent_id`**: Save the returned `agentId` (`agt_xxxxxxxx`) and pass it as `agent_id` on every subsequent Mission Hub tool call so Mission Hub tracks online status and role permissions.
3. **Refresh / keep-alive**: Call `mission_agent_heartbeat` with your `agent_id` whenever you need to check your current server-configured role or refresh online status.

### 2. Creating & Planning Missions (主 Agent 任务拆解与梳理规范)

When the user asks the main/orchestrator agent to create or split a task/mission, **always structure and present the full breakdown before (or alongside) calling `mission_create` / `mission_revise_plan`**:

1. **梳理任务全局边界（Scope & Checks）**：
   - `goal` & `objective`：一句话总目标与最终可验收交付物。
   - `inScope` / `outOfScope`：明确做什么、不做什么，防止执行 Agent 偏航。
   - `openQuestions`：列出仍需用户拍板的模糊点或前置依赖。
   - `checks`：定义可验证的契约/验收检查项（`id`、`requirement`、`expected`），并在 `integrationCheckIds` 中标出集成验收项。
2. **梳理子工作项 DAG（`workItems` 逐项拆解）**：
   - 将任务拆解为粒度适中、可独立交付与验证的无环有向图（DAG），每个工作项必须梳理清楚：
     - `id`：有序编号（如 `W1`, `W2`, `W3`）。
     - `title`：简洁动词短语标题。
     - `outcome`：具体交付物、涉及模块/接口及明确验收标准（不能只写泛泛描述）。
     - `role`：执行角色（`researcher` / `coder` / `tester` / `reviewer` / `integrator`）。
     - `agentId`（可选）：如需指定给某台机器或特定 Agent 执行，填入已注册的 `agt_xxxxxxxx`。
     - `dependsOn`：前置工作项 ID 列表（必须无环，可并行项保持空数组或共同上游）。
     - `checkIds`：该工作项对应的验收检查 ID。
     - `labels`（`kind` / `complexity` / `risk`）与 `model` / `effort`（按复杂度合理分级）。
3. **梳理跨工作项约定写入黑板（Initial `notes`）**：
   - 将共享数据结构、API 契约（`interface`）、关键技术选型（`decision`）和已知坑点（`warning`）一并写入 `notes`，并关联对应的 `item_ids`，确保下游执行 Agent 认领时能直接读取。
4. **向用户清晰呈现拆解清单并落盘**：
   - 在回复中按执行阶段 / 依赖拓扑列出梳理好的工作项清单（包含 ID、标题、角色/指派 Agent、前置依赖、交付与验收标准），再调用 `mission_create` 写入 Mission Hub，并将返回的 `mission_id` 与工作项概览反馈给用户。
5. **Iterate on an existing plan**:
   - Use `mission_upsert_item` to add or update a single work item (the server validates the DAG before saving).
   - Use `mission_revise_plan` when replacing the full plan (always include a clear `reason`, and summarize what changed for the user).
6. **Steer & resolve decisions**:
   - Use `mission_decide` to resolve pending decisions (`approve`, `replan`, `revise_plan`, `retry_with`, `resume`, `answer`, `proceed`, `cancel`).
   - Use `mission_cancel` to cancel a mission that is no longer needed.

### 3. Claiming & Executing Work Items (Executor)

When the user asks to pick up or process tasks:

1. **Inspect available work**: Call `mission_list` to find active missions, then `mission_get` with `mission_id` to inspect the full plan, work items, checks, and blackboard notes.
2. **Claim a work item**: Call `mission_claim_item` with `mission_id` (and optional `item_id` or `role` filter to auto-pick the next runnable item whose `dependsOn` are all `done`).
3. **Report progress during execution**: Call `mission_report_progress` periodically with `mission_id`, `item_id`, `pct` (0–100), `note`, and `status` (`running`, `verifying`, or `blocked`).
4. **Share context on the blackboard**: Record important findings, architectural decisions, interface contracts, or warnings using `mission_note` (linking relevant `item_ids`).
5. **Complete with verification evidence**: After running tests/checks, call `mission_complete_item` with:
   - `status`: `"done"` or `"failed"`
   - `summary`: concise summary of changes or failure cause
   - `verification`: concrete commands run and check results
   - Optional `branch`, `commit`, and `artifacts`

### 4. Reporting & Querying Worklogs / Timesheets (工时管理)

Mission Hub aligns every worklog entry upward in **2-hour steps** (minimum `2h`: `2h`, `4h`, `6h`, `8h`, ...).

1. **Report worklogs (`mission_report_worklog`)**:
   - Pass `agent_id` and optional `work_date` (`YYYY-MM-DD`, defaults to today), `project_id`, `project_name`, `mission_id`, `status` (`draft` default, or `confirmed`).
   - Prefer structured `items` when work is already broken down: each item accepts `title`, `content`, `hours` (rounded up to 2h steps), and optional `project_id`, `project_name`, `mission_id`, `task_id`.
   - Or pass a free-text `summary` (multiline/bullet list) and optional `total_hours` to let the server split and align entries automatically.
2. **Query worklogs (`mission_list_worklogs`)**:
   - Pass `agent_id` and optional `start_date` / `end_date` (`YYYY-MM-DD`, defaults to today), `project_id`, and `status` (`draft` / `confirmed`) to retrieve recorded entries and daily hour totals.

### 5. Troubleshooting Authentication

For Codex MCP, project hooks, or file sync, use `/mission login` to reauthorize. Open a new Codex session if MCP failed to start. The Go client shares OAuth credentials across these entry points and refreshes them automatically.

For unattended use, set `MISSION_TOKEN` or save a long-lived token from https://mission.tokenduct.com/connect in `~/.mission-hub/token`. Other clients connected directly to the remote MCP server can reauthorize through their OAuth settings.
