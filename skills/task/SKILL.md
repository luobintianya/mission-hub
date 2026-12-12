---
name: task
description: >-
  Unified /task command centered on Taskboard (with Mission Hub compatibility):
  list, status, triage, create/start, attach, claim/run, loop, comment, advance,
  approve/decide, resume, cancel, replay, and local cluster node management.
  Triggered via /task in the chat input.
---

# /task — 统一任务命令（Taskboard 为主，兼容 Mission 调度）

通过 `/task` 统一管理当前绑定项目（Taskboard）下任务的全生命周期——涵盖需求分级、拆解创建、状态看板、认领执行、循环消费上游任务、审批与阻塞恢复、历史回放及本机节点运维。`/task create` 必须先明确选定已有项目（`MISSION_PROJECT_ID`、`/project bind` 或 `/project use`）；显式使用 `/task start --mission` 时才创建 Mission。

## 支持的子命令

```text
# 查看与进度看板
/task [list] [status|关键词]
  查看当前绑定项目下的任务列表与依赖波次（task_list + project_get_deps）；
  若未绑定项目则列出活跃 Mission 与待执行工作项（mission_list）。

/task status [T-xxx|task-id|mission-id]
  不带参数时：汇总当前项目（或活跃 Mission）的执行进度看板——展示已执行完成多少个、失败/就绪/阻塞各多少个、
  当前正在执行的任务内容（编号、标题、阶段、进度百分比与最新说明）、最近完成列表及待拍板/阻塞项；
  带参数时：查看指定任务的完整 Spec、前置依赖、当前阶段、门禁与阻塞原因（task_get / mission_get）。

/task replay <T-xxx|task-id|mission-id>
  查看指定任务或 Mission 的关键事件、阶段流转、评论/黑板笔记与结果时间线（task_get / mission_get）。

# 需求评估、创建与接入
/task triage <需求>
  对用户需求进行复杂度分级，给出明确建议：
  - direct（直接动手改，无需建任务）
  - assisted（先 /project analysis 调研确认方案）
  - task（适合拆解为多阶段依赖 DAG，建议执行 /task create 落盘到当前项目）

/task create <需求或任务描述>
/task start [--plan <file>] [--mission] <目标>
  创建项目任务前必须已有明确选定的项目，使用该项目的 projectId 调用 task_create 并建立依赖 DAG（project_set_deps）；
  若需从 FS/需求文档拆解任务并关联原文档行信息以便后续增量更新，请使用 `/project fs <docPath>` / `/project fs sync <docPath>`；
  未选定项目时先列出已有项目供用户通过 /project bind 或 /project use 选择，不创建任务，也不自动改为 Mission。
  只有显式提供 --mission 时才调用 mission_create；--plan <file> 用于提供该 Mission 的计划文件。

/task attach <T-xxx|task-id|mission-id>
  读取指定任务/Mission 的完整 Spec、前置依赖结果、评论或黑板笔记，准备在本会话中继续协作或认领执行。

# 执行与持续循环
/task claim [T-xxx|task-id] [--role <role>] [--mission <id>]
/task run [T-xxx|task-id]
  认领并执行单个指定任务，或自动领取下一个前置依赖已全部通过的就绪（ready）任务。

/task loop [--max <N>] [--watch] [--interval <秒>] [--role <role>] [--mission <id>] [--stop-on-fail]
  循环持续处理上游任务：按依赖波次自动认领 → 执行 → 验证 → 提交完成 → 推进阶段，
  解锁下游任务后自动继续下一轮，直到队列清空、达到 --max 上限或遇到阻塞。

/task comment <T-xxx|task-id> <内容>
  向指定项目任务追加评论/进展说明（task_comment）。

/task advance <T-xxx|task-id>
  在门禁全部通过后，手动推进任务到下一个流水线阶段（task_advance）。

# 审批、决策与生命周期控制
/task approve <T-xxx|task-id|mission-id>
  批准待审批项：项目任务模式下在确认门禁后推进阶段（task_report_gate / task_advance）；
  Mission 模式下调用 mission_decide（action="approve"）批准待审批的计划或阶段。

/task decide <id> <decision-id> <action> [json|text]
  处理待拍板决策（mission_decide：approve / replan / revise_plan / retry_with / resume / answer / proceed / cancel）；
  项目任务模式下可将决策结论通过 task_comment / task_update_spec 沉淀并按需推进或重派。

/task resume <T-xxx|task-id|mission-id>
  恢复处于阻塞状态的任务/Mission：项目任务模式下检查阻塞原因并重新派发或继续认领；
  Mission 模式下调用 mission_decide（action="resume"）。

/task cancel <T-xxx|task-id|mission-id> [reason]
  取消指定任务/Mission：项目任务模式下记录取消原因并关闭/流转状态；
  Mission 模式下调用 mission_cancel。

# 本机集群节点运维
/task node status|start|stop
  检查或管理本机集群节点（mission-agy-node）：
  - status：检查 /tmp/mission-agy-node.log 与进程在线状态；
  - start / stop：提示通过插件页启停或运行本机 bin/start.sh -mode node-only。
```

## 模式自动判定

1. **项目任务模式（Taskboard，优先）**：满足以下任一条件时走项目任务闭环：
   - 传入了项目任务号（如 `T-001`）；
   - 未显式传入 `--mission`，且按绑定优先级解析到了已选 `projectId`（`MISSION_PROJECT_ID` > `<workspace>/.mission-hub/project.json` > `~/.mission-hub/active-project.json`）；当前仓库 `git remote` 仅用于提示候选项目，不作为任务创建的绑定依据。
2. **Mission 兼容模式**：显式指定了 `--mission <id>`，或当前未绑定项目且存在活跃 Mission 时，走 Mission 工作项闭环；`/task create` 永不自动切换到此模式。
3. **自动维护身份与模型**：首次调用 Mission/Taskboard 工具前，确保已通过 `mission_register_agent` 获取 `agent_id`（上报当前 `tool` 与执行 `model`）。
4. **参数容错**：用户仅输入 `/task` 时，等价于 `/task list` 并顺带给出常用子命令提示。

## 执行状态看板（`status`）

### 不带参数：`/task status`（总览执行数量与当前正在干什么）
1. **合并远端实况与本地快照**：
   - 优先读取本地执行状态快照 `~/.mission-hub/task-status.json`（由 `/task claim` 与 `/task loop` 在开始/心跳/完成时自动更新）；
   - 同时调用远端 MCP 获取最新实时状态：项目模式调用 `task_list(projectId)` + `project_get_deps(projectId)`（对进行中的任务补充 `task_get` 读取最新 dispatch 心跳与阶段）；Mission 模式调用 `mission_list` + `mission_get`。
2. **按固定结构清晰汇报**：
   - **当前上下文**：绑定项目名称（或 Mission ID）、运行模式（`loop` 循环中 / 单次执行 / 空闲）。
   - **执行统计**：
     - 本轮/会话已执行完成数与失败数（来自 `task-status.json`）；
     - 项目全局进度：已完成（`passed`/`done`）、进行中（`running`）、待认领就绪（`ready`）、依赖阻塞（`blocked`）与总任务数。
   - **当前正在执行的内容**：任务编号与标题（如 `T-004 实现订单导出接口`）、当前阶段（`dev`/`test`）、执行 Agent、进度百分比（`pct`）、最新进展说明（`note`）与开始时间；若当前空闲则明确说明“当前无进行中任务”并列出下一条就绪任务。
   - **最近已完成任务**：列出最近完成的 3–5 项任务编号、标题与简短结果摘要。
   - **阻塞与需关注项**：列出 `needsAttention`、失败原因或待人工拍板项（`decisions`）。

### 带参数：`/task status <T-xxx|task-id|mission-id>`
- 调用 `task_get`（或 `mission_get`）展示该任务的完整 Spec、当前阶段、活跃 dispatch 的进度与最新心跳、门禁状态及前置依赖阻塞项。

## 本地执行快照协议（`~/.mission-hub/task-status.json`）

在 `/task claim` 和 `/task loop` 启动、汇报进度（heartbeat）与完成/失败任务时，同步维护 `~/.mission-hub/task-status.json`，确保跨会话执行 `/task status` 也能准确看到本机累计执行数量与当前执行内容：

```json
{
  "projectId": "<project-uuid>",
  "projectName": "HK-OMS项目",
  "mode": "loop",
  "state": "running",
  "startedAt": "2026-12-06T12:00:00Z",
  "updatedAt": "2026-12-06T12:35:00Z",
  "completedCount": 3,
  "failedCount": 0,
  "currentTask": {
    "key": "T-004",
    "title": "实现订单导出接口",
    "stage": "dev",
    "pct": 60,
    "note": "已完成导出服务层，正在补全单元测试",
    "startedAt": "2026-12-06T12:20:00Z"
  },
  "completedTasks": [
    {"key": "T-001", "title": "升级 Spring Boot 3.3 依赖", "status": "done", "finishedAt": "2026-12-06T12:08:00Z"}
  ]
}
```

## 拆解创建任务（`create` / `start`）

1. **项目任务模式（`/task create` 与默认 `/task start`）**：
   - 按优先级确定当前已选项目的 `projectId`，调用 `project_list` 核对项目存在且可见，并在创建清单中标明项目名称与 ID。若未选定，仅展示项目候选并引导 `/project bind` 或 `/project use`，不得调用 `task_create` 或 `mission_create`。
   - 明确需求边界、交付物（`goal` / `nonGoals` / `acceptance` / `affectedFiles`）与子任务拆解清单，向用户展示后再显式传入已选 `projectId` 调用 `task_create`，确保每个新任务都归属该项目。
   - 如任务间存在先后依赖，调用 `project_set_deps` 一次性建立无环依赖 DAG，并用 `project_get_deps` 汇报首波就绪任务。
2. **显式 Mission 模式（`/task start --mission`）**：
   - 若提供 `--plan <file>`，读取该 JSON/Markdown 计划文件后直接提交 `mission_create`。
   - 否则拆解 `scope`、`checks`、DAG `workItems` 与初始 `notes`，向用户展示后调用 `mission_create`。

## 单次执行闭环（`claim` / `run`）

### A. 项目任务模式（Taskboard）
1. 确定当前 `projectId`（若未绑定则提示先用 `/project list` + `/project use` 或 `/project bind`）。
2. 调用 `project_get_deps(projectId)` 获取就绪任务列表（`ready`）：
   - 指定了 `T-xxx` 时调用 `task_get` 校验状态与前置依赖；未指定时优先领取首个就绪任务。
3. 确认当前 Agent 标识（`MISSION_AGENT_ID` 或通过 `mission_register_agent` 获取的 `agent_id`）。
4. 有指定模块时，向 task_list 和 task_claim 同时传入 projectId 和 module，只派发该模块中的就绪任务。执行以领取结果中的项目和任务模块为准。若当前阶段尚无排队派发，先调用 `task_dispatch(projectId, taskId, agent)`，再调用 `task_claim(agent, projectId)` 领取任务，严格遵循返回的 `prompt`（项目工程规则）、`permissions`（允许修改的文件路径）与 `spec`。
5. 执行代码/测试改动，耗时较长时调用 `task_heartbeat(dispatchId, agent, pct, note)` 续租并汇报进度。
6. 运行编译/单测等验证命令后：
   - 如有门禁项，调用 `task_report_gate(projectId, taskId, gateId, status, detail)`；
   - 调用 `task_complete(dispatchId, agent, summary, filesChanged, branch, commit, idempotencyKey)` 提交结果（失败时调 `task_fail`）；
   - 满足流转条件时调用 `task_advance(projectId, taskId)` 推进阶段。

### B. Mission 兼容模式
1. 调用 `mission_list` / `mission_claim_item(mission_id, item_id, role)` 认领下一个依赖全部 `done` 的工作项。
2. 阅读 `outcome`、验收 `checks`、`upstreamResults` 与黑板 `notes`。
3. 执行改动并调用 `mission_report_progress` 汇报进度，必要时调用 `mission_note` 沉淀契约或发现。
4. 验证通过后调用 `mission_complete_item` 提交 `status`、`summary` 和 `verification` 证据。

## 循环持续处理上游任务（`loop`）

执行 `/task loop` 时按以下循环状态机持续推进，确保高效且可控：

1. **每轮开始汇报与写快照**：更新 `~/.mission-hub/task-status.json`（`mode: "loop"`, `state: "running"`）并输出当前轮次进度（已完成数 / `--max` 上限、当前就绪任务数与剩余依赖阻塞数）。
2. **拉取下一个上游就绪任务**：
   - 项目模式：先查 `task_claim(agent, projectId)` 看是否已有上游派发好的任务；若返回空，再查 `project_get_deps(projectId)`，若存在 `ready` 任务则自动 `task_dispatch` + `task_claim`。
   - Mission 模式：调用 `mission_claim_item(mission_id, role)` 领取下一个可执行工作项。
   - 认领成功后立即将 `currentTask`（`key`、`title`、`stage`、`pct: 0`、`startedAt`）写入 `task-status.json`。
3. **执行单任务完整闭环**：按上述 `claim` 闭环完成开发、验证、门禁上报、提交完成与阶段推进（推进完成后下游任务会自动解锁为 `ready`）；每次心跳或完成时同步更新 `task-status.json` 中的 `pct`/`note`、`completedCount`/`failedCount` 与 `completedTasks`，任务结束时清空 `currentTask`。
4. **终止与等待策略**：
   - **全部完成**：无就绪任务且无未完成上游任务时，输出本轮循环汇总（完成的任务列表、关键变更、验证结果），建议运行 `/worklog` 上报工时并结束。
   - **达到上限**：完成数量达到 `--max N` 时优雅停止并汇报剩余就绪任务。
   - **遇到阻塞 / 失败**：
     - 某任务验证失败时先记录 `task_fail` / `mission_complete_item(status="failed")`；若指定了 `--stop-on-fail` 或同一任务连续失败 2 次，立即停止并向用户汇报根因；
     - 遇到需要人工拍板的决策、权限越界或上游全部被外部阻塞时，暂停循环并清晰列出阻塞原因。
   - **持续监听模式（`--watch`）**：当队列暂时为空但仍有上游任务在外部处理中时，如用户启用了 `--watch`，按 `--interval`（默认 60 秒）等待并继续拉取新就绪任务（优先使用定时调度工具而非空转 `sleep`）。
