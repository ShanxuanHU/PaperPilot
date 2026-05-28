# Automation Setup

Create these two recurring automations in your automation platform.

## 1. Morning Brief

- Name: `AI Morning Brief to Obsidian`
- Automation ID: `ai-morning-brief-to-obsidian`
- Schedule: every day at `10:00` Asia/Shanghai
- Working directory: this repository root
- Prompt file: `AUTOMATION_PROMPT_MORNING_BRIEF.md`

Purpose:

- skill-driven discovery and ranking of up to 10 papers
- repository-managed template generation, validation, and finalize

## 2. Zotero Deep Read

- Name: `Zotero Paper Deep Read to Obsidian`
- Automation ID: `zotero-paper-deep-read-to-obsidian`
- Schedule: every day at `10:00` Asia/Shanghai
- Working directory: this repository root
- Prompt file: `AUTOMATION_PROMPT_DEEP_READ.md`

Purpose:

- select one paper from the Zotero queue
- generate one deep-read note
- archive the paper back to Zotero

## Notes

- Morning brief is skill-driven. Do not wire it to `scripts/Start-MorningBriefWorkflow.ps1`.
- Deep read remains script-driven and should continue using `scripts/Start-DeepReadWorkflow.ps1`.
- Keep local secrets only in `.secrets/zotero.env`.
- Keep runtime outputs in `state/`; they are ignored by git.
