# PaperPilot

PaperPilot is a local-first automation toolkit for turning research papers into structured notes inside an Obsidian vault.

It supports two workflows:

- **Morning Brief**: generate one daily Chinese research brief summarizing up to 10 AI papers
- **Deep Read**: generate one Chinese deep-read note for a single paper from a Zotero queue and archive it back to Zotero

## Overview

The repository is split by responsibility:

- **Morning Brief** is **skill-driven** for paper discovery and ranking, then uses repository scripts for template generation, validation, and vault finalize.
- **Deep Read** is **script-driven** because it is tightly coupled to Zotero queue handling, PDF preparation, and pending sync recovery.

## Requirements

- Windows with PowerShell
- An Obsidian vault for research notes
- Zotero, if you want to use the deep-read workflow
- A local secrets file at `.secrets/zotero.env` for Zotero access

Optional:

- Set `PAPERPILOT_VAULT_ROOT` to override the default vault path

## Setup

Create a local secrets file:

```text
.secrets/zotero.env
```

With:

```text
ZOTERO_API_KEY=...
ZOTERO_USER_ID=...
```

If needed, override the default vault root:

```powershell
$env:PAPERPILOT_VAULT_ROOT = '<your-vault-root>'
```

## Usage

### Morning Brief

1. Use the skill:

```text
skills/paperpilot-morning-brief/SKILL.md
```

2. Save the selected papers as a JSON array shaped like:

```text
templates/morning-brief-papers.example.json
```

3. Generate the canonical template:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\New-MorningBriefTemplate.ps1 `
  -PapersJsonPath '.\state\morning-brief-papers.json'
```

4. Fill these fields only:

- `summary.overview`
- `summary.trends`
- `summary.reading_order`

5. Finalize the note:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Invoke-MorningBriefWorkflow.ps1 `
  -InputJsonPath '.\state\2026-05-28.morning-brief.json' `
  -FinalizeToVault
```

### Deep Read

1. Prepare one paper from the Zotero queue:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Start-DeepReadWorkflow.ps1
```

2. Fill the generated JSON using:

```text
skills/paperpilot-deep-read-note/SKILL.md
```

3. Finalize the note and archive the paper:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Invoke-DeepReadWorkflow.ps1 `
  -InputJsonPath '.\state\2026-05-28 - Example Paper Title.deep-read.json' `
  -FinalizeToVault
```

4. Retry pending Zotero sync manually if needed:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Retry-PendingZoteroSync.ps1
```

## Automation Setup

Create two recurring automations:

### 1. Morning Brief

- Name: `AI Morning Brief to Obsidian`
- Automation ID: `ai-morning-brief-to-obsidian`
- Schedule: daily at `10:00` (`Asia/Shanghai`)
- Working directory: this repository root
- Prompt file: `AUTOMATION_PROMPT_MORNING_BRIEF.md`

### 2. Deep Read

- Name: `Zotero Paper Deep Read to Obsidian`
- Automation ID: `zotero-paper-deep-read-to-obsidian`
- Schedule: daily at `10:00` (`Asia/Shanghai`)
- Working directory: this repository root
- Prompt file: `AUTOMATION_PROMPT_DEEP_READ.md`

## Repository Structure

- `scripts/` workflow entrypoints and shared PowerShell modules
- `skills/` Codex skill instructions
- `templates/` JSON examples and starter files
- `.secrets/` local secrets, ignored by git
- `state/` generated runtime files, ignored by git

## Notes

- Morning Brief does not touch Zotero.
- Deep Read never falls back to online paper search when the queue is empty.
- Deep Read keeps `state/pending_zotero_sync.json` if Zotero archive sync fails.
- Repository text files are intended to be stored as UTF-8.
