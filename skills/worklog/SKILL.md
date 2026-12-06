---
name: worklog
description: >-
  Summarize completed work and report or query 2-hour-aligned timesheet entries
  in Mission Hub (mission_report_worklog / mission_list_worklogs). Triggered
  via /worklog.
---

# /worklog — 上报或查询工时记录

当用户使用 `/worklog` 时：

1. **判断意图**：
   - 若用户想查看工时（如 `/worklog 查询`、`/worklog 本周`），调用 `mission_list_worklogs` 并汇总每日明细与总工时。
   - 若用户想上报工时（如 `/worklog 今天完成了...`），将工作内容拆分为清晰条目，按 **2 小时向上对齐步长**（`2h` / `4h` / `6h` / `8h`）调用 `mission_report_worklog`。
2. **输出确认结果**：返回已记录的日期、条目清单、对齐后的工时以及状态（`draft` / `confirmed`）。
