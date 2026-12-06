---
name: missionstatus
description: >-
  Inspect active missions, work-item DAG progress, blockers, and pending
  decisions in Mission Hub. Triggered via /missionstatus.
---

# /missionstatus — 查看 Mission 执行状态

当用户使用 `/missionstatus` 时：

1. 调用 `mission_list` 获取活跃及最近的 Mission 列表；若用户指定了 `mission_id`，直接调用 `mission_get` 获取详情。
2. 按清晰的概览格式向用户汇报：
   - 活跃 Mission 列表及整体状态；
   - 工作项进度统计（`done` / `running` / `pending` / `blocked` / `failed`）；
   - 当前正在执行的项、阻塞原因及需要用户拍板的待处理决策（`decisions`）。
3. 给出简短的下一步操作建议（例如 `/task claim`、`/task loop`、`mission_decide` 或 `/worklog`）。
