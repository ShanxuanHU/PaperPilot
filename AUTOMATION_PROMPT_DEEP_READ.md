# Zotero Paper Deep Read to Obsidian

Automation ID: `zotero-paper-deep-read-to-obsidian`

Work in this repository root.

Deep read remains script-driven. Do not generate a final Markdown note outside the repository workflow.

## Workflow

1. Run:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Start-DeepReadWorkflow.ps1
```

2. Read the returned JSON.
3. If `status` is `empty_queue`:
   - do not search online for a replacement paper
   - stop this run
4. If `status` is `ready_for_summary`:
   - read `input_template_path`
   - use `skills/paperpilot-deep-read-note/SKILL.md`
   - prefer `paper.local_pdf_path`
   - otherwise use `paper.pdf_url`
   - otherwise use `paper.url` and the abstract
   - fill the JSON `summary` fields and `images[*].caption`
   - write all filled content in Chinese; important academic terms should be Chinese first, with English in parentheses on first mention
5. Run:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Invoke-DeepReadWorkflow.ps1 -InputJsonPath "<input_template_path>" -FinalizeToVault
```

6. Report back:
   - paper title
   - note path
   - Zotero archive status
   - whether a failure went into pending sync
