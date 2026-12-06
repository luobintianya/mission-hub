---
name: mission
description: >-
  Unified /mission command aligned with Vali: create, inspect, attach, approve,
  decide, resume, cancel, replay, triage missions, and manage the local cluster
  Node (start|stop|status). Triggered via /mission in the chat input.
---

# /mission — 统一 Mission 命令（与 Vali 完全对齐）

本命令与 Vali 的 `/mission` 语法完全一致，并直接映射到 Mission Hub MCP 工具与本机集群节点管理。

## 支持的子命令

```text
/mission start [--hub] [--plan <file>] <goal>
  创建并拆解一个新 Mission（含 scope、checks、DAG workItems 与 notes），写入 Mission Hub。
  若提供 --plan <file>，读取该 JSON/Markdown 计划文件后直接提交。

/mission status [id]
  无 id 时调用 mission_list 列出活跃 Mission；
  有 id 时调用 mission_get 展示工作项 DAG、进度、阻塞项与待拍板决策。

/mission attach <id>
  读取指定 Mission 的完整上下文、黑板笔记与待执行工作项，准备在本会话中继续协作或认领（mission_claim_item）。

/mission approve <id>
  调用 mission_decide（action="approve"）批准待审批的 Mission 计划或阶段。

/mission decide <id> <decision-id> <action> [json|text]
  调用 mission_decide 处理待拍板决策（approve / replan / revise_plan / retry_with / resume / answer / proceed / cancel）。

/mission resume <id>
  调用 mission_decide（action="resume"）恢复处于 BLOCKED 状态的 Mission。

/mission cancel <id> [reason]
  调用 mission_cancel 取消指定 Mission。

/mission replay <id>
  查看指定 Mission 的关键事件与进展历史（调用 mission_get 读取 workItems、notes 与结果时间线）。

/mission triage <request>
  对用户需求进行复杂度分级，给出明确建议：
  - direct（直接动手改，无需建 Mission）
  - assisted（先 /startanalysis 调研确认方案）
  - mission（适合拆解为多阶段 DAG，建议执行 /mission start 或 /createproject）

/mission node status|start|stop
  检查或管理本机 Mission 集群节点（mission-agy-node）：
  - status：检查 /tmp/mission-agy-node.log 与进程在线状态；
  - start / stop：提示通过插件页启停或运行本机 bin/start.sh -mode node-only。
```

## 执行约定

1. **自动维护身份与模型**：首次调用 Mission 工具前确保已通过 `mission_register_agent` 获取 `agent_id`（上报当前 `tool` 与执行 `model`）。
2. **参数容错**：用户未提供子命令（仅输入 `/mission`）时，输出以上简洁用法并顺带展示当前活跃 Mission 列表（`mission_list`）。
3. **快捷别名兼容**：`/createproject` 等价于 `/mission start`，`/missionstatus` 等价于 `/mission status`，`/claimtask` 负责认领并执行下一个可执行工作项，`/startanalysis` 负责深度需求与代码分析。
