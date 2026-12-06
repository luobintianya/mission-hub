---
name: claimtask
description: >-
  Claim the next runnable work item from Mission Hub, execute it with live
  progress updates, verify the changes, and submit completion results.
  Triggered via /claimtask.
---

# /claimtask — 认领并执行 Mission 工作项

当用户使用 `/claimtask` 时，按以下闭环认领并完成工作项：

## 执行步骤

1. **查找并认领任务**：
   - 若未指定 `mission_id`，调用 `mission_list` 查看活跃 Mission；
   - 调用 `mission_claim_item` 认领指定工作项或自动领取下一个前置依赖已全部 `done` 的可执行工作项。
2. **阅读完整上下文**：
   - 读取返回的工作项 `outcome`、验收 `checks`、上游产物 `upstreamResults` 以及黑板 `notes`。
3. **执行并实时汇报进度**：
   - 按要求实现代码/文档改动，关键节点调用 `mission_report_progress`（`pct`、`note`、`status`）。
   - 如有共享契约或重要发现，调用 `mission_note` 同步到黑板。
4. **验证并提交完成**：
   - 运行编译、单测或相关验证命令；
   - 调用 `mission_complete_item` 提交 `status`（`done` / `failed`）、`summary` 和 `verification` 证据，并向用户简要汇报结果。
