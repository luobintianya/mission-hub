---
name: project
description: >-
  Bind, switch, inspect, analyze/decompose, create, and execute tasks under a
  Mission Hub Taskboard project
  (/project list|bind|use|switch|status|unbind|analysis|create|tasks|run).
  Triggered via /project in the chat input.
---

# /project — 绑定、切换项目并执行项目任务

通过 `/project` 命令将当前工作区或全局会话绑定到 Mission Hub「项目协作（Taskboard）」中的指定项目，随时切换项目干活，并直接拉取和执行项目下的任务。

## 本地绑定文件与解析优先级

与 `hooks/load-project.sh` 保持完全一致，按以下优先级确定当前项目：

1. 环境变量 `MISSION_PROJECT_ID`（最高优先级）
2. **工作区级绑定**：`<workspace>/.mission-hub/project.json`（由 `/project bind` 写入，适合一个本地仓库固定对应一个项目）
3. **全局活跃项目**：`~/.mission-hub/active-project.json`（由 `/project use` / `/project switch` 写入，适合跨目录随时切换当前干活的项目）
4. **Git Remote 自动匹配**：当前仓库的 `git remote` 与项目 `repoUrl` 自动匹配

绑定文件统一使用以下 JSON 格式：

```json
{
  "projectId": "<project-uuid>",
  "name": "HK-OMS项目",
  "repoUrl": "https://github.com/okka-oms/oms-hk.git",
  "defaultBranch": "main",
  "updatedAt": "2026-12-06T12:00:00Z"
}
```

## 支持的子命令

```text
/project [status]
  显示当前绑定的项目（含绑定来源）、仓库匹配情况、待办/就绪任务概览。

/project list
  调用 list_projects 列出所有可见项目，标记当前绑定的项目。

/project bind <项目名称|ID|序号>
  将当前工作区绑定到指定项目（写入 <workspace>/.mission-hub/project.json），
  并立即加载该项目的工程规则与就绪任务。

/project use <项目名称|ID|序号>
/project switch <项目名称|ID|序号>
  切换全局当前干活的项目（写入 ~/.mission-hub/active-project.json），
  立即加载新项目的工程规则与待办任务。若当前工作区存在指向其他项目的
  .mission-hub/project.json，向用户提示并询问是否一并更新或解绑工作区。

/project unbind [--workspace|--global|--all]
  解除本地项目绑定，恢复按当前仓库 git remote 自动匹配。

/project analysis [需求/主题/T-xxx]
  以架构师视角对当前项目需求或代码库做深度拆解分析：输出架构现状与约束、方案对比、
  风险与待澄清项、任务拆解草案（含依赖 DAG）；用户确认后可直接落盘为项目任务。

/project create <需求或任务描述>
  在当前绑定项目下拆解并创建任务（create_task），自动整理依赖关系（set_project_deps）。
  等价于 /task create；若需创建多阶段 Mission 调度计划，可使用 /task start --mission。

> 查看、认领、执行或循环持续处理项目下的任务请使用 `/task`（如 `/task list`、`/task claim`、`/task loop`）；
> 若用户输入 `/project tasks` 或 `/project run`，直接按对应 `/task list` / `/task claim` 流程执行。
```

## 执行步骤

### 1. 列出 / 解析目标项目
- 调用 Taskboard MCP 工具 `list_projects` 获取所有可见项目。
- 若用户传入的是项目名称关键字、项目 ID 或列表序号，模糊匹配唯一项目；若有多个候选或未传参数（如仅输入 `/project use`），列出候选项目让用户选择。

### 2. 绑定或切换项目（`bind` / `use` / `switch`）
1. 写入对应的绑定 JSON 文件（自动创建父目录 `.mission-hub`）：
   - `bind`：写入 `<workspace>/.mission-hub/project.json`
   - `use` / `switch`：写入 `~/.mission-hub/active-project.json`
   - 若执行 `bind`，顺带检查 `.gitignore`，提醒用户按团队习惯决定是否忽略 `.mission-hub/project.json`。
2. **立即刷新当前会话的工程规则**：调用插件目录下的 `hooks/load-project.sh`（传入 `MISSION_PROJECT_ID=<projectId>`），将新项目的工程规则与建议插件立即加载到当前会话上下文中，无需重开会话。
3. **仓库一致性检查**：若目标项目配置了 `repoUrl`，比对当前工作目录的 `git remote`，如不一致则友好提醒用户确认是否需要切换到对应本地仓库目录。
4. 调用 `get_deps(projectId)` 或 `list_tasks(projectId)` 简要汇报当前项目的就绪任务，并提示可直接执行 `/task claim` 或 `/task loop` 开始干活。

### 3. 需求与代码库拆解分析（`analysis`）
1. **锁定上下文**：按优先级确定当前绑定的 `projectId`；若传入具体任务号（如 `T-008`）则调用 `get_task` 读取任务规格，若关联 `mission_id` 则调用 `mission_get` 读取目标与黑板笔记，否则结合当前工作区代码库展开分析。
2. **代码库与现状调研**：检索相关模块、核心数据模型、API 契约与现有测试，定位真实约束与复用点，避免凭空假设。
3. **输出结构化拆解分析报告**：
   - **现状与约束**：现有架构、关键文件及边界条件；
   - **方案对比与推荐**：列出 1–2 个可行方案、利弊权衡及推荐结论；
   - **风险与待澄清项（Open Questions）**：标出需要产品/用户拍板的决策点；
   - **任务拆解与依赖草案**：给出建议的任务清单（含交付物、验收标准、影响文件及先后依赖 DAG）。
4. **沉淀与落地**：
   - 如关联项目任务可调用 `add_comment` / `update_spec` 沉淀结论；如关联 Mission 可调用 `mission_note` 写入黑板（`decision` / `interface` / `warning`）；
   - 用户确认拆解草案后，可直接衔接 `/project create`（`create_task` + `set_project_deps`）写入当前项目。

### 4. 在当前项目下创建并拆解任务（`create`）
1. 先按优先级确定当前绑定的 `projectId`（未绑定时先引导 `/project bind` 或 `/project use`）。
2. 明确需求边界、交付物（`goal` / `nonGoals` / `acceptance` / `affectedFiles`）与子任务拆解清单，向用户展示后再调用 `create_task` 逐项写入当前项目。
3. 如任务间存在先后依赖，调用 `set_project_deps` 一次性建立无环依赖 DAG，并用 `get_deps` 汇报首波就绪任务。

### 5. 执行项目下的任务
- 统一交由 `/task` 闭环处理：单个任务用 `/task claim [T-xxx]`，连续循环处理上游任务用 `/task loop`。
