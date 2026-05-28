# PaperPilot

Local-first tooling for two Obsidian automation flows:

- `ai-morning-brief-to-obsidian`: skill-driven morning brief generation with repository-managed templating and vault finalize
- `zotero-paper-deep-read-to-obsidian`: script-driven deep reading for one Zotero queue paper plus Zotero archive sync

## Current Workflow

### 1. Morning Brief

- Discovery is skill-driven, not fixed-script-driven
- Codex should use `skills/paperpilot-morning-brief/SKILL.md` to gather and rank papers
- Repository scripts are still used for:
  - generating the canonical input template
  - validating the rendered Markdown
  - finalizing the note into the vault
- Does not create Top 3 detailed analyses
- Does not touch Zotero

Entry points:

- `skills/paperpilot-morning-brief/SKILL.md`
- `scripts/New-MorningBriefTemplate.ps1`
- `scripts/Invoke-MorningBriefWorkflow.ps1`

Deprecated morning-brief discovery script:

- `scripts/Start-MorningBriefWorkflow.ps1`

### 2. Zotero Deep Read

- Retries pending Zotero sync first
- Selects one unread paper from `paper_queue.bib`
- If queue is empty, stops with `empty_queue`
- Never falls back to online paper search
- Downloads local PDF when possible
- Best-effort extracts arXiv source images into `state/_assets/...`
- Writes a structured JSON template first
- Renders one Chinese deep-read note in a `paper-analyze` style
- Archives the paper out of the queue collection in Zotero
- Keeps `state/pending_zotero_sync.json` when Zotero sync fails

Entry scripts:

- `scripts/Start-DeepReadWorkflow.ps1`
- `scripts/Invoke-DeepReadWorkflow.ps1`

## Shared Behavior

- Zotero secrets are read only from `D:\Code_Projects\PaperPilot\.secrets\zotero.env`
- Working JSON / Markdown staging files are written into `state/`
- Extracted assets are written into `state/_assets/`
- Final notes are copied into the Obsidian vault by finalize scripts

## Morning Brief Example

1. Let Codex use `skills/paperpilot-morning-brief/SKILL.md` to collect up to 10 papers.
2. Save the selected papers as a JSON array.
   See `templates/morning-brief-papers.example.json`.
3. Generate the canonical template:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\New-MorningBriefTemplate.ps1 `
  -PapersJsonPath '.\state\morning-brief-papers.json'
```

4. After filling summary fields, finalize:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Invoke-MorningBriefWorkflow.ps1 `
  -InputJsonPath '.\state\2026-05-28.morning-brief.json' `
  -FinalizeToVault
```

## Deep Read Example

Prepare one deep-read template:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Start-DeepReadWorkflow.ps1
```

Finalize a filled deep-read template:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Invoke-DeepReadWorkflow.ps1 `
  -InputJsonPath '.\state\2026-05-28 - Example Paper Title.deep-read.json' `
  -FinalizeToVault
```

Retry pending Zotero sync manually:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Retry-PendingZoteroSync.ps1
```

## Deprecated

The old single-task flow is deprecated:

- `AUTOMATION_PROMPT.md`
- `scripts/Start-DailyPaperWorkflow.ps1`
- `scripts/Invoke-DailyPaperWorkflow.ps1`
- `templates/daily-paper-input.example.json`
- `skills/paperpilot-daily-note/SKILL.md`

They are kept only for compatibility and should not be used as new automation entry points.
