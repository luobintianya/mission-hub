---
name: project
description: >-
  Select, bind, switch, sync, inspect, analyze and maintain modules in an existing
  Mission Hub Taskboard project
  (/project list|bind|use|switch|sync|status|unbind|analysis|modules|fs|tasks|run|files).
  Triggered via /project in the chat input.
---

# /project — 选择现有项目并在该项目下工作

通过 `/project` 从 Mission Hub「项目协作（Taskboard）」中选择已有项目，将当前工作区或全局会话绑定到该项目，再开展项目分析、FS 拆解和任务工作。`/project` 不创建项目；选定项目后使用 `/task create` 在该项目下创建任务。

`/project modules`、`/project analysis`、`/project fs`、`/project files`、`/project sync` 及项目任务操作必须先确定一个已选项目（`MISSION_PROJECT_ID`、工作区绑定或全局活跃项目）。`/project list`、`/project bind`、`/project use` 可用于首次选择。仅匹配到 Git Remote 时，先展示候选项目并通过 `/project bind` 或 `/project use` 明确选定，再继续操作。没有已选项目时不得对项目或任务执行写入。

## 本地绑定文件与解析优先级

前三级用于确认已选项目；`hooks/load-project.sh` 的 Git Remote 自动匹配仅用于加载上下文，不能代替命令操作前的项目选择：

1. 环境变量 `MISSION_PROJECT_ID`（最高优先级）
2. **工作区级绑定**：`<workspace>/.mission-hub/project.json`（由 `/project bind` 写入，适合一个本地仓库固定对应一个项目）
3. **全局活跃项目**：`~/.mission-hub/active-project.json`（由 `/project use` / `/project switch` 写入，适合跨目录随时切换当前干活的项目）
4. **Git Remote 候选匹配**：当前仓库的 `git remote` 与项目 `repoUrl` 匹配时，展示候选项目；由用户通过 `/project bind` 或 `/project use` 选定后再执行项目操作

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
  已选项目时显示项目（含绑定来源）、仓库匹配情况、待办/就绪任务概览；
  未选项目时列出可选项目，引导使用 /project bind 或 /project use 选定。

/project list
  调用 project_list 列出所有可见项目，标记当前绑定的项目。

/project bind <项目名称|ID|序号>
  将当前工作区绑定到指定项目（写入 <workspace>/.mission-hub/project.json），
  并立即加载该项目的工程规则与就绪任务。

/project use <项目名称|ID|序号>
/project switch <项目名称|ID|序号>
  切换全局当前干活的项目（写入 ~/.mission-hub/active-project.json），
  立即加载新项目的工程规则与待办任务。若当前工作区存在指向其他项目的
  .mission-hub/project.json，向用户提示并询问是否一并更新或解绑工作区。

/project unbind [--workspace|--global|--all]
  解除本地项目绑定；可展示当前仓库 git remote 匹配的候选项目，但不自动选定。

/project sync
  立即从 Mission Hub 拉取当前项目的工程规则、项目专属 Skills 与插件清单，
  同步落盘到工作区 .mission-hub/synced/（不修改仓库原有目录，自动写入本机 .git/info/exclude），
  并清理切换项目后残留的旧项目 Skill。

/project files <status|push|pull|sync> --folder <本地目录> [--project <项目ID>] [--prefix <项目内目录>] [--delete] [--prefer local|mission]
  调用插件目录下的 `bash bin/start.sh files`，原样传入参数。
  先用 status 查看目标项目和目录的差异。冲突时保留两端。用户明确选择冲突处理方向后，可用 sync --prefer local 或 sync --prefer mission。
  只有显式传入 --delete 才传播已同步文件的删除。上传只写入项目文档。要让 Wiki 检索某个版本，请在项目文档中分享该版本。

/project fs [bind|split|sync|update|diff|status] [docPath] [--module <module>]
  在当前绑定项目下管理 FS 文档及其任务来源，完整流程见下文「FS 文档命令」。

/project modules [sync]
  梳理当前项目模块并展示差异。sync 或用户明确要求更新时，将有依据的变更写回项目。

/project analysis [需求/主题/T-xxx]
  基于已选项目的需求、工程规则与代码库做拆解分析：输出架构现状与约束、方案对比、
  风险与待澄清项、任务拆解草案（含依赖 DAG）；用户确认后可直接落盘为项目任务。

> 查看、认领、执行或循环持续处理项目下的任务请使用 `/task`（如 `/task list`、`/task claim`、`/task loop`）；
> 若用户输入 `/project tasks` 或 `/project run`，直接按对应 `/task list` / `/task claim` 流程执行。
```

## 梳理与更新项目模块

用户要求梳理模块、维护模块说明或同步项目模块时采用此流程。仅分析时输出草案。

1. 确认已选项目，调用 `project_list(projectId)` 读取模块、说明、仓库、任务数与 FS 绑定。核对本地仓库和项目仓库，避免将其他仓库内容写入。列出未能检查的仓库。
2. 结合项目规则、README、目录、路由、服务入口、实际调用关系、FS 与 `task_list`，按业务职责归纳模块。复用已有模块的准确名称，勿将每个文件夹都视为模块。说明写清职责、关键相对路径和直接依赖，多仓库注明所属仓库。保留人工补充的信息，对缺少依据的内容标记待核实。
3. 对比新增、说明变更、未变和存疑项。仅在用户要求更新或执行 sync 时调用 `project_update_modules`，仅提交有依据且有变化的条目。示例参数为 `{"projectId":"<id>","modules":[{"name":"order","description":"负责订单创建与查询。入口在 src/orders，依赖库存服务。"}]}`。说明会整段替换，省略则保留，空字符串清除。疑似改名或移除单独报告，不自动改任务或 FS 归属。
4. 写入后用 `project_list(projectId)` 回读核对并报告结果。无差异则跳过写入。权限不足时提供差异清单，说明需要项目管理员权限与 tasks:write。

## 执行步骤

### 1. 列出 / 解析目标项目
- 调用 Taskboard MCP 工具 `project_list` 获取所有可见项目。
- 若用户传入的是项目名称关键字、项目 ID 或列表序号，模糊匹配唯一项目；若有多个候选或未传参数（如仅输入 `/project use`），列出候选项目让用户选择。
- 项目不存在时提示先在 Mission Hub 创建项目，不通过 `/project` 创建。

### 2. 绑定或切换项目（`bind` / `use` / `switch`）
1. 写入对应的绑定 JSON 文件（自动创建父目录 `.mission-hub`）：
   - `bind`：写入 `<workspace>/.mission-hub/project.json`
   - `use` / `switch`：写入 `~/.mission-hub/active-project.json`
   - 若执行 `bind`，顺带检查 `.gitignore`，提醒用户按团队习惯决定是否忽略 `.mission-hub/project.json`。
2. **立即刷新并同步当前项目的规则、Skills 与插件清单**：调用插件目录下的 `hooks/load-project.sh`（传入 `MISSION_PROJECT_ID=<projectId>`），一次性将新项目的工程规则、专属 Skills 与插件清单同步到 `<workspace>/.mission-hub/synced/`（自动清理旧项目残留 Skill）并加载到当前会话上下文中，无需重开会话。若用户执行 `/project sync`，直接调用 `hooks/sync-project.sh` 汇报同步结果。
3. **仓库一致性检查**：若目标项目配置了 `repoUrl`，比对当前工作目录的 `git remote`，如不一致则友好提醒用户确认是否需要切换到对应本地仓库目录。
4. 调用 `project_get_deps(projectId)` 或 `task_list(projectId)` 简要汇报当前项目的就绪任务，并提示可直接执行 `/task claim` 或 `/task loop` 开始干活。

### 3. 需求与代码库拆解分析（`analysis`）
1. **锁定上下文**：确认已有明确选定的 `projectId`，并读取该项目的工程规则、模块与相关任务；未选定时先执行项目选择流程。若传入具体任务号（如 `T-008`）则调用 `task_get` 读取任务规格，若关联 `mission_id` 则调用 `mission_get` 读取目标与黑板笔记，否则结合当前工作区代码库展开分析。
2. **代码库与现状调研**：检索相关模块、核心数据模型、API 契约与现有测试，定位真实约束与复用点，避免凭空假设。
3. **输出结构化拆解分析报告**：
   - **现状与约束**：现有架构、关键文件及边界条件；
   - **方案对比与推荐**：列出 1–2 个可行方案、利弊权衡及推荐结论；
   - **风险与待澄清项（Open Questions）**：标出需要产品/用户拍板的决策点；
   - **任务拆解与依赖草案**：给出建议的任务清单（含交付物、验收标准、影响文件及先后依赖 DAG）。
4. **沉淀与落地**：
   - 如关联项目任务可调用 `task_comment` / `task_update_spec` 沉淀结论；如关联 Mission 可调用 `mission_note` 写入黑板（`decision` / `interface` / `warning`）；
   - 用户确认拆解草案后，可衔接 `/task create`（`task_create` + `project_set_deps`）写入已选项目。

### 4. 执行项目下的任务
- 统一交由 `/task` 闭环处理：单个任务用 `/task claim [T-xxx]`，连续循环处理上游任务用 `/task loop`。

## FS 文档命令 — 绑定并拆解 FS 文档生成任务项（含项目/模块归属与原文档行信息）

通过 `/project fs` 将本地功能规格文档（FS / PRD / 需求文档）**绑定到指定项目或项目下的具体模块**，并拆解为当前项目（Taskboard）下的结构化任务项与依赖 DAG：
- 每个 FS 文档通过 `project_bind_fs` 绑定到 **整个项目**（`module: ""`）或 **指定模块**（如 `module: "order"`）；
- 每个拆解出来的任务必须明确归属的 **项目（`projectId`）** 与 **模块（`module`）**，并在 `spec.sourceRefs` 中精确记录原文档路径、1-based 起止行号、章节标识与内容摘要哈希；
- 后续 FS 文档发生增改删时，可通过 `/project fs sync` 自动比对原文档与已有任务，准确判定需要 **新增任务**、**更新已有任务**、**仅同步行号偏移** 或 **人工确认废弃**。

### 支持的子命令

```text
/project fs bind <docPath> [--module <module>] [--title <title>]
  将文档绑定到当前项目（不传 --module 表示项目级文档；传入 --module 表示模块级文档），
  调用 project_bind_fs 写入项目配置（若为新模块会自动收录进项目 modules 列表）。

/project fs <docPath> [--module <module>] [--dry-run]
/project fs split <docPath> [--module <module>] [--dry-run]
  读取 FS 文档（带精确行号），确认目标项目与模块归属并自动完成 FS 绑定（project_bind_fs），
  按模块边界拆解为结构化任务项与依赖 DAG，为每个任务写入 module 与 spec.sourceRefs。
  若检测到该项目下已有关联此文档的任务，自动切换为 sync 增量比对模式，避免重复建任务。

/project fs sync [docPath] [--module <module>]
/project fs update [docPath] [--module <module>]
  FS 文档更新后的增量对齐：
  - 传入 docPath 时比对指定文档；
  - 省略 docPath 时，自动读取当前项目已绑定的 fsDocs（可配合 --module 仅同步某模块的 FS）；
  按 excerptHash → section → 行区间重叠 的优先级与最新文档逐段比对，
  输出「新增 / 更新 / 仅刷新行号 / 无变更 / 原段落已删」对比清单，确认后落盘。

/project fs diff [docPath] [--module <module>]
  仅执行增量比对并输出变更预览清单（只读，不修改远端任务）。

/project fs status [docPath] [--module <module>]
  展示当前项目（或指定文档/模块）已绑定的 FS 文档、各章节/行区间与项目任务（key、module、状态、阶段）的覆盖情况，
  标出未覆盖段落或内容已漂移的任务。
```

### 项目/模块归属与原文档行信息规范

#### 1. FS 绑定与任务 `module` 继承规则
- **模块级 FS**（`project_bind_fs(projectId, docPath, module="order")`）：
  - 该文档拆解出的所有任务默认归属 `projectId` + `module="order"`；
  - 调用 `task_create` 时显式传入 `module`（若省略且 `spec.sourceRefs[0].docPath` 已绑定模块，服务端也会自动继承该模块）。
- **项目级 FS**（`project_bind_fs(projectId, docPath, module="")`）：
  - 适用于跨多个模块的整体 FS 文档；拆解时需按业务/架构边界为每个任务显式指定其所属 `module`（优先复用项目已配置的 `modules` 列表，如 `auth`、`order`、`billing`、`settings`）。
- **任务可见性**：拆解清单与汇报结果中，每个任务必须清晰标明 **`项目` + `模块` + `原文档行范围`**，确保任何人和执行 Agent 一眼就能知道任务在哪个项目的哪个模块里。

#### 2. 原文档行信息（`spec.sourceRefs`）

每个由 FS 文档拆解出的任务，必须在 `spec.sourceRefs` 中携带至少一条来源定位记录（跨多个章节的任务可填多条）：

```json
{
  "docPath": "docs/fs/order-export.md",
  "startLine": 42,
  "endLine": 78,
  "section": "3.2 订单导出",
  "excerptHash": "a1b2c3d4e5f6",
  "excerpt": "支持按创建时间与状态筛选订单并导出 CSV 文件"
}
```

字段约束：
- **`docPath`（必填）**：相对仓库根目录的规范路径，不带前导 `./`（例如 `docs/fs/order-export.md`）。
- **`startLine` / `endLine`（必填）**：原文档中的 **1-based 起止行号（闭区间）**，必须基于实际读取的行号，禁止估算或编造。
- **`section`（强烈建议）**：对应章节标题或需求编号（如 `3.2 订单导出`、`FR-004`），作为文档行号大范围平移后的主锚点。
- **`excerptHash`（强烈建议）**：`startLine..endLine` 对应原文做空白规范化后的 SHA-256 前 12 位十六进制字符，用于零误判区分「内容真的改了」还是「仅行号上下平移」。
- **`excerpt`（可选）**：不超过 80 字的段落首句或要点摘要，便于看板详情与人工复核。

#### 精确获取行号与计算 `excerptHash`

读取文档时，优先使用带行号的文件读取工具（或 `nl -ba <docPath>`），并用以下命令为任意行区间计算稳定的 `excerptHash`（不依赖人工手算）：

```bash
bash <插件目录>/bin/start.sh excerpt-hash docs/fs/order-export.md 42 78
```

### 执行步骤

#### 1. 锁定目标项目、已有模块与 FS 绑定
1. 确认当前已明确选定 `projectId`（`MISSION_PROJECT_ID` > `<workspace>/.mission-hub/project.json` > `~/.mission-hub/active-project.json`）；若只有 `git remote` 匹配，先展示候选项目并通过 `/project bind` 或 `/project use` 选定。未选定时不执行 FS 绑定、拆解或任务写入。
2. 调用 `project_list` 读取该项目的 `name`、`modules`（已有模块清单）与 `fsDocs`（已绑定 FS 文档列表）。
3. 规范化 `<docPath>`（转为相对仓库根目录路径，去掉前导 `./`），检查 `fsDocs` 中是否已有绑定：
   - 若已绑定且用户未传 `--module`，沿用已绑定的 `module`；
   - 若尚未绑定：若用户传入 `--module <m>` 则按模块级绑定；若未传，则根据文档内容判断是模块级还是项目级 FS，在拆解确认时一并确认并调用 `project_bind_fs(projectId, docPath, module, title)`。
4. 调用 `task_list(projectId, docPath="<docPath>")` 检查该项目下是否已有绑定到该 FS 文档的任务：
   - 执行 `/project fs` 或 `/project fs split` 时，如果返回非空任务列表，主动告知用户“检测到该文档已有 N 个关联任务，自动切换为增量同步（`/project fs sync`）以防重复创建”，并按下方「增量同步」流程处理。

#### 2. 绑定 FS 文档（`bind`）
- 调用 `project_bind_fs(projectId, docPath, module, title, description)`；
- 汇报绑定结果（项目名、文档路径、绑定范围：`整个项目` 或 `模块 <module>`，以及当前项目已配置的模块列表）。

#### 3. 首次拆解 FS 文档（`split`）
1. **通读文档并建立行号索引**：完整读取 `<docPath>`（确保拿到精确 1-based 行号），梳理文档目录结构、功能点、接口/数据契约、非功能约束及待澄清项。
2. **结合代码库与工程规则拆解**：遵循项目工程规则（如 `AGENTS.md` 中的领域模块边界），将 FS 拆解为粒度适中、可独立开发与验收的任务清单。每个任务明确：
   - **`projectId`**（目标项目）与 **`module`**（所属模块，模块级 FS 继承绑定模块，项目级 FS 按任务职责显式标注模块）
   - `title`、`type`（如 `feature` / `chore` / `refactor` / `docs`）、`labels`
   - `spec.goal`、`spec.nonGoals`、`spec.acceptance`、`spec.affectedFiles`
   - **`spec.sourceRefs`**：精确的 `docPath`、`startLine`、`endLine`、`section`、`excerptHash`、`excerpt`
   - `dependsOn`：任务间先后依赖关系（必须无环）
3. **展示拆解清单等待确认**：先标明 **目标项目** 与 **FS 绑定范围（整个项目 / 指定模块）**，再按依赖波次输出结构化清单，清晰列出每个任务的：
   - 临时编号、**所属模块（`module`）**、标题、类型、**原文档行范围（`docPath#Lstart-Lend [section]`）**、前置依赖、核心验收标准
   - 如有需求歧义或未决项，单独列出「待澄清问题（Open Questions）」
   - 若指定了 `--dry-run`，到此结束不落盘。
4. **写入 Taskboard**：用户确认后：
   - 若该 FS 尚未绑定或绑定信息有更新，先调用 `project_bind_fs(projectId, docPath, module, title)` 完成绑定；
   - 逐项调用 `task_create(projectId, title, module, type, labels, spec={..., sourceRefs}, dependsOn)` 落盘；
   - 若涉及多任务复杂依赖，调用 `project_set_deps(projectId, dependencies)` 一次性校验并保存无环 DAG；
   - 调用 `project_get_deps(projectId)` 汇报新创建的任务编号（含项目、模块与首波就绪任务）。

#### 4. 文档更新后的增量同步（`sync` / `update` / `diff`）
当用户更新了 FS 文档并运行 `/project fs sync [docPath] [--module <module>]`（或 `/project fs diff`）时，严格按以下确定性规则判定每个章节/段落应**新增**还是**更新**：

1. **确定待同步文档与现状**：
   - 若省略 `docPath`，从 `project_list` 读取当前项目的 `fsDocs`（若指定了 `--module`，仅保留对应模块的绑定文档）；
   - 调用 `task_list(projectId, docPath="<docPath>")` 获取该文档所有关联任务（返回摘要中已包含 `projectId`、`module`、`sourceRefs`、`status`、`stage`）；
   - 对需要细粒度比对的任务，按需调用 `task_get(taskId, projectId)` 读取完整 `spec`。
2. **扫描最新 FS 文档**：带行号读取最新 `<docPath>`，按功能章节/需求块划分候选段落，并计算每块的 `startLine`、`endLine`、`section` 与 `excerptHash`。
3. **五类变更判定规则（按优先级从高到低）**：
   - **① `UNCHANGED`（无变更，跳过）**：已有任务的 `sourceRefs` 中 `excerptHash` 与最新文档块完全一致，且 `startLine`/`endLine` 未变化。
   - **② `RELOCATE`（仅行号偏移，刷新定位）**：`excerptHash` 完全一致，仅因文档上方增删内容导致 `startLine`/`endLine` 平移。无需修改任务目标或验收标准，仅调用 `task_update_spec(taskId, projectId, sourceRefs=[...])` 刷新最新行号。
   - **③ `UPDATE`（已有任务内容变更，更新规格）**：通过 `section`（章节标题/需求编号）或行区间重叠匹配到已有任务，但该块内容与 `excerptHash` 已发生变化：
     - 若任务处于 **`draft` / `in_progress` / `gate_failed`**（尚未最终通过）：生成更新后的 `goal`/`nonGoals`/`acceptance`/`affectedFiles`/`sourceRefs`（必要时含 `title`、`module`），标记为 **`UPDATE`**。
     - **已完成任务保护**：若匹配到的任务已为 **`passed` 或 `awaiting_signoff`**，**默认不直接覆盖已完成任务的历史规格**，而是标记为 **`ADD_FOLLOWUP`（建议新增增量变更任务，继承原任务的 `projectId` 与 `module`，并将原任务加入 `dependsOn`）**，同时在清单中提醒用户：可按推荐“新建变更任务”，也可显式要求“更新原任务”。
   - **④ `ADD`（文档新增功能，新增任务）**：最新 FS 文档中存在未被任何现有任务 `sourceRefs` 覆盖的新章节或新增功能行区间，拆解为新任务草案（含 `module` 与 `sourceRefs`）并标记为 **`ADD`**。
   - **⑤ `ORPHAN`（原文档段落已删，待人工确认）**：已有任务的 `sourceRefs` 对应章节和内容在新 FS 中均已移除。**严禁自动取消或删除任务**，标记为 **`ORPHAN`** 交由用户决定是否执行 `/task cancel`。
4. **输出增量比对报告**：按 `ADD` / `ADD_FOLLOWUP` / `UPDATE` / `RELOCATE` / `ORPHAN` / `UNCHANGED` 分组清晰呈现，每条注明：
   - 动作类型、项目与模块（`project` / `module`）、关联任务号（新增标 `NEW`）、旧行范围 → 新行范围、章节名、变更摘要
   - 若为 `/project fs diff`，到此结束不写远端。
5. **用户确认后落盘**：
   - `RELOCATE`：调用 `task_update_spec(taskId, projectId, sourceRefs=...)` 静默对齐行号；
   - `UPDATE`：调用 `task_update_spec(taskId, projectId, title?, module?, goal?, nonGoals?, acceptance?, affectedFiles?, sourceRefs=...)` 更新规格，并调用 `task_comment(taskId, projectId, text=...)` 记录本次 FS 同步的变更说明与新旧行号；
   - `ADD` / `ADD_FOLLOWUP`：调用 `task_create(projectId, title, module, ...)` 创建新任务（带 `spec.sourceRefs`），如有跨任务依赖再调用 `project_set_deps(...)` 更新依赖 DAG；
   - 汇总本次同步结果（项目、模块、新增 N 个、更新 M 个、行号同步 K 个、待确认废弃 R 个）。

#### 5. 查看文档覆盖状态（`status`）
1. 调用 `project_list` 查看当前项目所有已绑定的 `fsDocs`（含绑定范围：整个项目 / 具体模块）与 `modules`。
2. 对目标文档调用 `task_list(projectId, docPath="<docPath>")` 并读取本地 `<docPath>`，按行号升序列出 `docPath#Lstart-Lend [section]`、`key`、`module`、`title`、`status`、`stage`，并对比当前文档的 `excerptHash`，标出已漂移或尚未覆盖的段落。
