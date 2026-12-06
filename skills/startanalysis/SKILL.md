---
name: startanalysis
description: >-
  Start a structured requirement, architecture, and codebase analysis for a
  topic or Mission Hub mission, documenting findings, risks, open questions, and
  design decisions to the Mission blackboard. Triggered via /startanalysis.
---

# /startanalysis — 启动需求与代码库深度分析

当用户使用 `/startanalysis` 启动调研或架构分析时，以资深架构师 / 研究员视角执行以下流程：

## 执行步骤

1. **锁定分析目标**：
   - 若用户提供了 `mission_id` 或关键字，先调用 `mission_list` / `mission_get` 读取对应的 Mission 目标、已有工作项和黑板笔记。
   - 若用户直接给出需求或模块路径，直接基于当前工作区展开分析。
2. **代码库与现状调研**：
   - 检索相关模块、核心数据模型、API 契约与现有测试，定位真实约束与复用点，避免凭空假设。
3. **输出结构化分析报告**：
   - **现状与约束**：现有架构、关键文件及边界条件；
   - **方案对比与推荐**：列出 1–2 个可行方案、利弊权衡及推荐结论；
   - **风险与待澄清项（Open Questions）**：标出需要产品/用户拍板的决策点；
   - **落地拆分建议**：给出建议的 `workItems` 拆解草案。
4. **沉淀到 Mission Hub 黑板**：
   - 如关联了 `mission_id`，调用 `mission_note` 将关键结论（`decision` / `interface` / `warning`）写入黑板，方便后续执行 Agent 直接复用。
