# AI Morning Brief to Obsidian

Automation ID: `ai-morning-brief-to-obsidian`

Work in this repository root.

Morning-brief paper discovery is now skill-driven. Do not rely on a fixed repository search script to choose papers. Use the repository skill for discovery and ranking, then use repository scripts only for template generation, validation, and vault finalize.

## Workflow

1. Read `skills/paperpilot-morning-brief/SKILL.md`.
2. Discover and rank up to 10 papers using the skill.
3. Save the selected papers as a JSON array compatible with `templates/morning-brief-papers.example.json`.
4. Run:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\New-MorningBriefTemplate.ps1 -PapersJsonPath "<papers-json-path>"
```

5. Read the returned JSON and get `input_template_path`.
6. Fill only:
   - `summary.overview`
   - `summary.trends`
   - `summary.reading_order`
   - ensure every paper-list abstract snippet is also Chinese, because `摘要速览` is rendered from `papers[*].abstract`
7. Do not add Top 3 detailed analysis blocks.
8. Do not invent a second schema.
9. Do not handwrite the final Markdown outside the repository flow.
10. Run:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\Invoke-MorningBriefWorkflow.ps1 -InputJsonPath "<input_template_path>" -FinalizeToVault
```

11. Report back:
   - brief date
   - number of papers
   - final note path

## Rules

- Follow an `evil-read-arxiv` style agentic workflow for discovery and ranking.
- Allow dynamic source switching and fallback when upstream sources are unstable.
- Final summary output must be Chinese only.
- The entire final note must be Chinese-first, including `papers[*].abstract` / `摘要速览`.
- Important academic terms should be written in Chinese first, with English in parentheses on first mention.
- If external sources are unstable, explain the downgrade path clearly.
