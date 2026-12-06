---
name: createproject
description: >-
  Create and plan a new project / mission in Mission Hub with structured scope,
  acceptance checks, decomposed work-item DAG, and blackboard notes. Triggered
  via /createproject in the chat input.
---

# /createproject — 创建并规划新项目 / Mission

当用户使用 `/createproject` 发起新项目或大需求时，按以下流程完成结构化拆解并落盘到 Mission Hub：

## 执行步骤

1. **确认 Agent 身份**：若尚未注册或未拿到 `agent_id`，先调用 `mission_register_agent`（带上 `name`、`tool`、`role` 和当前执行模型 `model`）。
2. **明确项目全局边界**：
   - 若用户描述过于简略，先提出 1–3 个最关键的澄清问题；若意图已明确则直接进入拆解。
   - 梳理 `goal`（一句话总目标）、`objective`（最终交付物）、`inScope` / `outOfScope`、`openQuestions` 及 `checks`（验收检查项）。
3. **拆解可执行工作项 DAG（`workItems`）**：
   - 按 `W1`、`W2`、`W3`... 编号，明确每项的 `title`、`outcome`（具体产物与验收标准）、`role`（`researcher` / `coder` / `tester` / `reviewer` / `integrator`）、`dependsOn`（无环依赖）、`checkIds`、`model` / `effort`。
   - 如有明确指派对象，可填入对应 `agentId`。
4. **整理初始黑板约定（`notes`）**：
   - 将共享接口契约（`interface`）、架构选型（`decision`）和风险提示（`warning`）写入 `notes`。
5. **调用 `mission_create` 落盘并汇报**：
   - 调用 `mission_create` 创建 Mission，并向用户清晰输出 `mission_id`、工作项拓扑清单以及下一步建议（如使用 `/startanalysis` 或 `/claimtask` 启动执行）。
