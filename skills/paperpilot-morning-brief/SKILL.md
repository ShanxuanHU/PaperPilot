---
name: paperpilot-morning-brief
description: Generate a Chinese AI morning brief note by autonomously discovering, filtering, and ranking up to 10 recent papers, then filling PaperPilot's morning-brief JSON template and finalizing it into Obsidian. Use when the task is the daily academic morning brief rather than Zotero deep reading.
---

# PaperPilot Morning Brief

Use this skill to drive the morning brief as an agentic workflow. Do not rely on `scripts/Start-MorningBriefWorkflow.ps1` for paper discovery.

## Workflow

1. Discover candidate papers from multiple sources.
2. Rank and deduplicate them.
3. Write a `papers` JSON file that matches the morning-brief template schema.
4. Run `scripts/New-MorningBriefTemplate.ps1` to generate the real input template.
5. Fill only `summary.overview`, `summary.trends`, and `summary.reading_order`.
6. Run `scripts/Invoke-MorningBriefWorkflow.ps1 -FinalizeToVault`.

## Discovery Strategy

Follow the `evil-read-arxiv` style strategy:

- Prefer a mixed search path instead of a single fixed query.
- Treat `arXiv` as the recent-paper source.
- Treat `Semantic Scholar` or a comparable accessible source as the hot-paper source.
- If one source is unstable, continue with the other source instead of failing immediately.
- Keep at most 10 final papers.

## Candidate Selection

Prefer papers in these areas:

- embodied AI
- agents
- multimodal vision
- foundation models
- machine learning

Score papers pragmatically using:

- relevance
- recency
- popularity
- quality signals

Deduplicate by arXiv ID first, then by normalized title.

## Required Paper Shape

The temporary `papers` JSON file must be an array of objects with these fields:

- `arxiv_id`
- `title`
- `authors`
- `abstract`
- `published`
- `url`
- `pdf_url`
- `matched_domain`
- `matched_categories`
- `score`
- `existing_note_path`

`score` should include:

- `total`
- `domain`
- `recency`
- `popularity`
- `quality`

Extra fields are allowed, but do not remove the required ones.

`abstract` is not a raw dump requirement. Because the final `摘要速览` section is rendered directly from `papers[*].abstract`, write it in concise Chinese. Important academic terms should be Chinese first, with English in parentheses on first mention.

## Summary Writing

Fill the generated template only.

### `summary.overview`

- Write 1-3 short paragraphs.
- Summarize the main signal across the selected papers.
- Important academic terms should be Chinese first, with English in parentheses on first mention.

### `summary.trends`

- Prefer short Markdown bullets.
- Call out recurring methods, benchmarks, problem settings, or shifts in emphasis.

### `summary.reading_order`

- Explain which papers should be read first.
- Separate papers that deserve deep reading from papers that can be skimmed quickly.

## Output Constraints

- Final summary output must be Chinese only.
- The full final note must stay Chinese-first, including each paper's `摘要速览`.
- Important academic terms should be Chinese first, with English in parentheses on first mention.
- Do not add Top 3 detailed analysis blocks.
- Do not invent a second schema.
- Do not bypass repository scripts for the final note.
