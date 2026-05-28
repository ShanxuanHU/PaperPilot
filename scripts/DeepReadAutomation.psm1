Set-StrictMode -Version Latest

Import-Module (Join-Path $PSScriptRoot 'DailyPaperAutomation.psm1') -Force -DisableNameChecking

function Get-DeepReadLabels {
    [CmdletBinding()]
    param()

    return (ConvertFrom-Json @'
{
  "core_info": "\u6838\u5fc3\u4fe1\u606f",
  "research_problem": "\u7814\u7a76\u95ee\u9898",
  "method_overview": "\u65b9\u6cd5\u6982\u8ff0",
  "key_innovations": "\u5173\u952e\u521b\u65b0",
  "images": "\u56fe\u793a\u4e0e\u56fe\u6ce8",
  "no_images": "\u672a\u63d0\u53d6\u5230\u53ef\u76f4\u63a5\u590d\u7528\u7684\u8bba\u6587\u56fe\u7247\uff1b\u8bf7\u7ed3\u5408\u539f\u6587\u56fe\u8868\u9605\u8bfb\u3002",
  "image_caption": "\u56fe\u6ce8\uff1a",
  "experimental_results": "\u5b9e\u9a8c\u7ed3\u679c",
  "deep_analysis": "\u6df1\u5ea6\u5206\u6790",
  "related_work_comparison": "\u4e0e\u76f8\u5173\u8bba\u6587\u5bf9\u6bd4",
  "technical_positioning": "\u6280\u672f\u8def\u7ebf\u5b9a\u4f4d",
  "future_work": "\u672a\u6765\u5de5\u4f5c\u5efa\u8bae",
  "comprehensive_evaluation": "\u6211\u7684\u7efc\u5408\u8bc4\u4ef7",
  "my_notes": "\u6211\u7684\u7b14\u8bb0",
  "related_papers": "\u76f8\u5173\u8bba\u6587",
  "external_resources": "\u5916\u90e8\u8d44\u6e90",
  "read_date": "\u9605\u8bfb\u65e5\u671f",
  "paper_id": "\u8bba\u6587 ID",
  "authors": "\u4f5c\u8005",
  "topic_collection": "\u4e3b\u9898\u5f52\u6863",
  "source": "\u6765\u6e90"
}
'@)
}

function Get-DeepReadAutomationConfig {
    [CmdletBinding()]
    param()

    $config = Get-DefaultAutomationConfig
    $config | Add-Member -NotePropertyName DeepReadNoteDirectory -NotePropertyValue (Join-Path $config.VaultRoot 'Papers\DeepRead') -Force
    return $config
}

function Get-DeepReadRequiredSummaryFieldNames {
    [CmdletBinding()]
    param()

    return @(
        'research_problem'
        'method_overview'
        'key_innovations'
        'experimental_results'
        'deep_analysis'
        'related_work_comparison'
        'technical_positioning'
        'future_work'
        'comprehensive_evaluation'
        'my_notes'
        'related_papers'
        'external_resources'
    )
}

function Get-DeepReadRequiredSections {
    [CmdletBinding()]
    param()

    $labels = Get-DeepReadLabels
    return @(
        $labels.core_info
        $labels.research_problem
        $labels.method_overview
        $labels.images
        $labels.experimental_results
        $labels.deep_analysis
        $labels.related_work_comparison
        $labels.technical_positioning
        $labels.future_work
        $labels.comprehensive_evaluation
        $labels.my_notes
        $labels.related_papers
        $labels.external_resources
    )
}

function Get-DeepReadInputTemplate {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$PaperRecord
    )

    $images = @()
    if ($PaperRecord.PSObject.Properties.Name -contains 'images' -and $PaperRecord.images) {
        $images = @($PaperRecord.images)
    }

    return [PSCustomObject]@{
        paper = [PSCustomObject]@{
            title                 = $PaperRecord.title
            read_date             = if ($PaperRecord.read_date) { $PaperRecord.read_date } else { (Get-Date -Format 'yyyy-MM-dd') }
            source                = $PaperRecord.source
            authors               = $PaperRecord.authors
            year                  = if ($PaperRecord.PSObject.Properties.Name -contains 'year') { $PaperRecord.year } else { $null }
            abstract              = if ($PaperRecord.PSObject.Properties.Name -contains 'abstract') { $PaperRecord.abstract } else { $null }
            venue_or_arxiv        = if ($PaperRecord.PSObject.Properties.Name -contains 'venue_or_arxiv') { $PaperRecord.venue_or_arxiv } else { '' }
            url                   = $PaperRecord.url
            zotero_key            = if ($PaperRecord.PSObject.Properties.Name -contains 'zotero_key' -and $PaperRecord.zotero_key) { $PaperRecord.zotero_key } else { '' }
            arxiv_id              = $PaperRecord.arxiv_id
            topic_collection      = $PaperRecord.topic_collection
            zotero_archive_status = if ($PaperRecord.zotero_archive_status) { $PaperRecord.zotero_archive_status } else { 'Pending' }
            zotero_archive_error  = $null
            note_path             = $null
            full_text_access      = if ($PaperRecord.PSObject.Properties.Name -contains 'full_text_access') { $PaperRecord.full_text_access } else { 'available' }
            pdf_url               = if ($PaperRecord.PSObject.Properties.Name -contains 'pdf_url') { $PaperRecord.pdf_url } else { $null }
            local_pdf_path        = if ($PaperRecord.PSObject.Properties.Name -contains 'local_pdf_path') { $PaperRecord.local_pdf_path } else { $null }
            asset_directory       = if ($PaperRecord.PSObject.Properties.Name -contains 'asset_directory') { $PaperRecord.asset_directory } else { $null }
            selection_reason      = if ($PaperRecord.PSObject.Properties.Name -contains 'selection_reason') { $PaperRecord.selection_reason } else { $null }
        }
        summary = [PSCustomObject]@{
            research_problem         = ''
            method_overview          = ''
            key_innovations          = ''
            experimental_results     = ''
            deep_analysis            = ''
            related_work_comparison  = ''
            technical_positioning    = ''
            future_work              = ''
            comprehensive_evaluation = ''
            my_notes                 = ''
            related_papers           = ''
            external_resources       = ''
        }
        images = $images
        tags = @('#paper', '#deep-read', '#ai')
    }
}

function Test-DeepReadInput {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$InputObject
    )

    $errors = New-Object System.Collections.Generic.List[string]
    if ($InputObject.PSObject.Properties.Name -notcontains 'paper') {
        $errors.Add('Missing root object: paper') | Out-Null
    }
    if ($InputObject.PSObject.Properties.Name -notcontains 'summary') {
        $errors.Add('Missing root object: summary') | Out-Null
    }
    if ($errors.Count -gt 0) {
        return $errors
    }

    $paper = $InputObject.paper
    foreach ($required in @('title', 'read_date', 'source', 'authors', 'venue_or_arxiv', 'url', 'topic_collection', 'zotero_archive_status')) {
        if ($paper.PSObject.Properties.Name -notcontains $required -or [string]::IsNullOrWhiteSpace([string]$paper.$required)) {
            $errors.Add("Missing paper field: $required") | Out-Null
        }
    }

    $summary = $InputObject.summary
    foreach ($fieldName in Get-DeepReadRequiredSummaryFieldNames) {
        if ($summary.PSObject.Properties.Name -notcontains $fieldName -or [string]::IsNullOrWhiteSpace([string]$summary.$fieldName)) {
            $errors.Add("Missing summary field: $fieldName") | Out-Null
        }
    }

    $images = @()
    if ($InputObject.PSObject.Properties.Name -contains 'images' -and $InputObject.images) {
        $images = @($InputObject.images)
    }
    foreach ($image in $images) {
        if ($image.PSObject.Properties.Name -notcontains 'caption' -or [string]::IsNullOrWhiteSpace([string]$image.caption)) {
            $errors.Add('Missing image field: caption') | Out-Null
        }
    }

    return $errors
}

function Convert-DeepReadInputToRecord {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$InputObject
    )

    $paper = $InputObject.paper
    $images = @()
    if ($InputObject.PSObject.Properties.Name -contains 'images' -and $InputObject.images) {
        $images = @($InputObject.images)
    }

    return [PSCustomObject]@{
        title                 = $paper.title
        authors               = $paper.authors
        year                  = if ($paper.PSObject.Properties.Name -contains 'year') { $paper.year } else { $null }
        abstract              = if ($paper.PSObject.Properties.Name -contains 'abstract') { $paper.abstract } else { $null }
        venue_or_arxiv        = if ($paper.PSObject.Properties.Name -contains 'venue_or_arxiv') { $paper.venue_or_arxiv } else { '' }
        url                   = $paper.url
        arxiv_id              = $paper.arxiv_id
        zotero_key            = $paper.zotero_key
        read_date             = $paper.read_date
        note_path             = if ($paper.PSObject.Properties.Name -contains 'note_path') { $paper.note_path } else { $null }
        topic_collection      = $paper.topic_collection
        source                = $paper.source
        zotero_archive_status = $paper.zotero_archive_status
        zotero_archive_error  = if ($paper.PSObject.Properties.Name -contains 'zotero_archive_error') { $paper.zotero_archive_error } else { $null }
        pdf_url               = if ($paper.PSObject.Properties.Name -contains 'pdf_url') { $paper.pdf_url } else { $null }
        local_pdf_path        = if ($paper.PSObject.Properties.Name -contains 'local_pdf_path') { $paper.local_pdf_path } else { $null }
        asset_directory       = if ($paper.PSObject.Properties.Name -contains 'asset_directory') { $paper.asset_directory } else { $null }
        images                = $images
    }
}

function New-DeepReadMarkdown {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$InputObject
    )

    $errors = @(Test-DeepReadInput -InputObject $InputObject)
    if ($errors.Count -gt 0) {
        throw ('Invalid deep read input: ' + ($errors -join '; '))
    }

    $labels = Get-DeepReadLabels
    $paper = $InputObject.paper
    $summary = $InputObject.summary
    $authorsText = Convert-AuthorsToDisplayText -Authors $paper.authors
    $safePaperId = if ($paper.arxiv_id) { "arXiv:$($paper.arxiv_id)" } elseif ($paper.zotero_key) { $paper.zotero_key } else { '--' }
    $zoteroIdText = '--'
    if (-not [string]::IsNullOrWhiteSpace([string]$paper.zotero_key) -and -not [string]::IsNullOrWhiteSpace([string]$paper.arxiv_id)) {
        $zoteroIdText = "$($paper.zotero_key) / arXiv:$($paper.arxiv_id)"
    }
    elseif (-not [string]::IsNullOrWhiteSpace([string]$paper.zotero_key)) {
        $zoteroIdText = $paper.zotero_key
    }
    elseif (-not [string]::IsNullOrWhiteSpace([string]$paper.arxiv_id)) {
        $zoteroIdText = "arXiv:$($paper.arxiv_id)"
    }

    $tags = @($InputObject.tags)
    if ($tags.Count -eq 0) {
        $tags = @('#paper', '#deep-read', '#ai')
    }

    $frontmatterLines = @(
        '---'
        "date: `"$($paper.read_date)`""
        "paper_id: `"$safePaperId`""
        "title: `"$($paper.title)`""
        "authors: `"$authorsText`""
        "topic_collection: `"$($paper.topic_collection)`""
        'status: "analyzed"'
        "zotero_archive_status: `"$($paper.zotero_archive_status)`""
        'tags:'
    )
    foreach ($tag in $tags) {
        $frontmatterLines += "  - $tag"
    }
    $frontmatterLines += '---'

    $coreInfoLines = @(
        "$($labels.read_date): $($paper.read_date)"
        "$($labels.paper_id): $safePaperId"
        "$($labels.authors): $authorsText"
        "$($labels.topic_collection): $($paper.topic_collection)"
        "$($labels.source): $($paper.source)"
        "Venue / arXiv: $($paper.venue_or_arxiv)"
        "URL: $($paper.url)"
        "Zotero Key / arXiv ID: $zoteroIdText"
        "Zotero Archive Status: $($paper.zotero_archive_status)"
    )
    if ($paper.PSObject.Properties.Name -contains 'pdf_url' -and $paper.pdf_url) {
        $coreInfoLines += "PDF URL: $($paper.pdf_url)"
    }
    if ($paper.PSObject.Properties.Name -contains 'local_pdf_path' -and $paper.local_pdf_path) {
        $coreInfoLines += "Local PDF Path: $($paper.local_pdf_path)"
    }

    $sectionMap = @(
        [PSCustomObject]@{ title = $labels.experimental_results; body = $summary.experimental_results }
        [PSCustomObject]@{ title = $labels.deep_analysis; body = $summary.deep_analysis }
        [PSCustomObject]@{ title = $labels.related_work_comparison; body = $summary.related_work_comparison }
        [PSCustomObject]@{ title = $labels.technical_positioning; body = $summary.technical_positioning }
        [PSCustomObject]@{ title = $labels.future_work; body = $summary.future_work }
        [PSCustomObject]@{ title = $labels.comprehensive_evaluation; body = $summary.comprehensive_evaluation }
        [PSCustomObject]@{ title = $labels.my_notes; body = $summary.my_notes }
        [PSCustomObject]@{ title = $labels.related_papers; body = $summary.related_papers }
        [PSCustomObject]@{ title = $labels.external_resources; body = $summary.external_resources }
    )

    $lines = New-Object System.Collections.Generic.List[string]
    foreach ($line in $frontmatterLines) {
        $lines.Add($line) | Out-Null
    }
    $lines.Add('') | Out-Null
    $lines.Add("# $($paper.title)") | Out-Null
    $lines.Add('') | Out-Null
    $lines.Add("## $($labels.core_info)") | Out-Null
    foreach ($item in $coreInfoLines) {
        $lines.Add("- $item") | Out-Null
    }
    $lines.Add('') | Out-Null
    $lines.Add("## $($labels.research_problem)") | Out-Null
    $lines.Add([string]$summary.research_problem) | Out-Null
    $lines.Add('') | Out-Null
    $lines.Add("## $($labels.method_overview)") | Out-Null
    $lines.Add([string]$summary.method_overview) | Out-Null
    $lines.Add('') | Out-Null
    $lines.Add("### $($labels.key_innovations)") | Out-Null
    $lines.Add([string]$summary.key_innovations) | Out-Null
    $lines.Add('') | Out-Null
    $lines.Add("## $($labels.images)") | Out-Null

    $images = @()
    if ($InputObject.PSObject.Properties.Name -contains 'images' -and $InputObject.images) {
        $images = @($InputObject.images)
    }
    if ($images.Count -eq 0) {
        $lines.Add($labels.no_images) | Out-Null
        $lines.Add('') | Out-Null
    }
    else {
        foreach ($image in $images) {
            $relativePath = if ($image.PSObject.Properties.Name -contains 'relative_path' -and $image.relative_path) { [string]$image.relative_path } else { $null }
            $caption = [string]$image.caption
            if ($relativePath) {
                $lines.Add("![[{0}|800]]" -f $relativePath) | Out-Null
            }
            $lines.Add("> $($labels.image_caption)$caption") | Out-Null
            $lines.Add('') | Out-Null
        }
    }

    foreach ($section in $sectionMap) {
        $lines.Add("## $($section.title)") | Out-Null
        $lines.Add([string]$section.body) | Out-Null
        $lines.Add('') | Out-Null
    }

    $lines.Add('## Tags') | Out-Null
    $lines.Add(($tags -join ' ')) | Out-Null

    return ($lines -join "`r`n")
}

function Test-DeepReadMarkdown {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Markdown
    )

    $labels = Get-DeepReadLabels
    $errors = New-Object System.Collections.Generic.List[string]
    $normalizedMarkdown = $Markdown -replace "`r`n", "`n" -replace "`r", "`n"

    if ($normalizedMarkdown -notmatch '(?ms)^---\n.+?\n---\n') {
        $errors.Add('Missing YAML frontmatter') | Out-Null
    }
    if ($normalizedMarkdown -notmatch '(?m)^# .+$') {
        $errors.Add('Missing H1 title') | Out-Null
    }
    foreach ($sectionName in Get-DeepReadRequiredSections) {
        if ($normalizedMarkdown -notmatch ("(?m)^## " + [regex]::Escape($sectionName) + '$')) {
            $errors.Add("Missing section: $sectionName") | Out-Null
        }
    }
    foreach ($field in @($labels.read_date, $labels.paper_id, $labels.authors, $labels.topic_collection, $labels.source, 'Venue / arXiv', 'URL', 'Zotero Key / arXiv ID', 'Zotero Archive Status')) {
        if ($normalizedMarkdown -notmatch ("(?m)^- " + [regex]::Escape($field) + ':')) {
            $errors.Add("Missing core info field: $field") | Out-Null
        }
    }
    if ($normalizedMarkdown -notmatch ("(?m)^### " + [regex]::Escape($labels.key_innovations) + '$')) {
        $errors.Add("Missing subsection: $($labels.key_innovations)") | Out-Null
    }
    if ($normalizedMarkdown -notmatch '(?m)^## Tags$') {
        $errors.Add('Missing Tags section') | Out-Null
    }

    return $errors
}

Export-ModuleMember -Function *
