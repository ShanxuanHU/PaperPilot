# Deprecated Single-Task Prompt

旧的单体 `daily-zotero-ai-paper-to-obsidian` 自动化已弃用。

请改用以下两个独立自动化提示词：

- `AUTOMATION_PROMPT_MORNING_BRIEF.md`
- `AUTOMATION_PROMPT_DEEP_READ.md`

新结构说明：

- 学术早报：`scripts/Start-MorningBriefWorkflow.ps1` → `scripts/Invoke-MorningBriefWorkflow.ps1`
- 论文精读：`scripts/Start-DeepReadWorkflow.ps1` → `scripts/Invoke-DeepReadWorkflow.ps1`

旧脚本 `Start-DailyPaperWorkflow.ps1` / `Invoke-DailyPaperWorkflow.ps1` 仅保留兼容，不应再作为新的自动化入口。
