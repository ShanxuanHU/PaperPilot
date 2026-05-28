Set-StrictMode -Version Latest

Import-Module (Join-Path $PSScriptRoot 'DailyPaperAutomation.psm1') -Force -DisableNameChecking

function Get-MorningBriefLabels {
    [CmdletBinding()]
    param()

    return (ConvertFrom-Json @'
{
  "embodied_ai": "\u5177\u8eab\u667a\u80fd",
  "agents": "\u667a\u80fd\u4f53",
  "multimodal_vision": "\u591a\u6a21\u6001\u4e0e\u89c6\u89c9",
  "foundation_models": "\u5927\u6a21\u578b",
  "machine_learning": "\u673a\u5668\u5b66\u4e60",
  "title_suffix": "\u5b66\u672f\u65e9\u62a5",
  "overview": "\u4eca\u65e5\u6982\u89c8",
  "trends": "\u7814\u7a76\u8d8b\u52bf",
  "reading_order": "\u9605\u8bfb\u987a\u5e8f",
  "paper_list": "\u8bba\u6587\u5217\u8868",
  "source_summary": "\u6765\u6e90\u8bf4\u660e",
  "paper_count": "\u8bba\u6587\u6570\u91cf",
  "authors": "\u4f5c\u8005",
  "published": "\u53d1\u5e03\u65e5\u671f",
  "domain": "\u65b9\u5411",
  "score": "\u8bc4\u5206",
  "links": "\u94fe\u63a5",
  "existing_note": "\u5df2\u6709\u7b14\u8bb0",
  "existing_note_link": "\u5df2\u6709\u7cbe\u8bfb",
  "abstract_glance": "\u6458\u8981\u901f\u89c8"
}
'@)
}

function Get-MorningBriefAutomationConfig {
    [CmdletBinding()]
    param()

    $labels = Get-MorningBriefLabels
    $config = Get-DefaultAutomationConfig
    $config | Add-Member -NotePropertyName MorningBriefNoteDirectory -NotePropertyValue (Join-Path $config.VaultRoot 'Papers\MorningBrief') -Force
    $config | Add-Member -NotePropertyName MorningBriefTopN -NotePropertyValue 10 -Force
    $config | Add-Member -NotePropertyName MorningBriefArxivMaxResults -NotePropertyValue 60 -Force
    $config | Add-Member -NotePropertyName MorningBriefRecentDays -NotePropertyValue 30 -Force
    $config | Add-Member -NotePropertyName MorningBriefHotLookbackDays -NotePropertyValue 365 -Force
    $config | Add-Member -NotePropertyName MorningBriefS2LimitPerDomain -NotePropertyValue 30 -Force
    $config | Add-Member -NotePropertyName MorningBriefS2RequestIntervalSeconds -NotePropertyValue 2 -Force
    $config | Add-Member -NotePropertyName MorningBriefS2RateLimitWaitSeconds -NotePropertyValue 10 -Force
    $config | Add-Member -NotePropertyName MorningBriefDomains -NotePropertyValue @(
        [PSCustomObject]@{
            name = $labels.embodied_ai
            priority = 5
            categories = @('cs.RO', 'cs.AI', 'cs.CV')
            keywords = @('embodied', 'robot', 'robotics', 'manipulation', 'navigation', 'world model', 'vision-language-action', 'vla')
        }
        [PSCustomObject]@{
            name = $labels.agents
            priority = 4
            categories = @('cs.AI', 'cs.CL', 'cs.MA')
            keywords = @('agent', 'agentic', 'multi-agent', 'planning', 'tool use', 'workflow', 'orchestration')
        }
        [PSCustomObject]@{
            name = $labels.multimodal_vision
            priority = 4
            categories = @('cs.CV', 'cs.CL', 'cs.MM')
            keywords = @('multimodal', 'vision-language', 'visual grounding', 'video generation', 'image generation', 'vlm', 'mllm')
        }
        [PSCustomObject]@{
            name = $labels.foundation_models
            priority = 3
            categories = @('cs.CL', 'cs.AI', 'cs.LG')
            keywords = @('large language model', 'llm', 'reasoning', 'alignment', 'fine-tuning', 'in-context', 'foundation model')
        }
        [PSCustomObject]@{
            name = $labels.machine_learning
            priority = 2
            categories = @('cs.LG', 'cs.AI')
            keywords = @('machine learning', 'representation learning', 'diffusion', 'reinforcement learning', 'policy', 'optimization')
        }
    ) -Force

    return $config
}

function Get-MorningBriefRequiredSummaryFieldNames {
    [CmdletBinding()]
    param()

    return @('overview', 'trends', 'reading_order')
}

function Get-MorningBriefRequiredSections {
    [CmdletBinding()]
    param()

    $labels = Get-MorningBriefLabels
    return @($labels.overview, $labels.trends, $labels.reading_order, $labels.paper_list)
}

function Get-MorningBriefNotePath {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Config,

        [Parameter(Mandatory)]
        [string]$Date
    )

    $labels = Get-MorningBriefLabels
    $fileName = '{0} - {1}.md' -f $Date, $labels.title_suffix
    return Join-Path $Config.MorningBriefNoteDirectory $fileName
}

function Get-MorningBriefExistingNotesIndex {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Config
    )

    $papersRoot = Join-Path $Config.VaultRoot 'Papers'
    if (-not (Test-Path -LiteralPath $papersRoot)) {
        return @{}
    }

    $index = @{}
    $files = Get-ChildItem -LiteralPath $papersRoot -File -Recurse -Filter *.md -ErrorAction SilentlyContinue
    foreach ($file in $files) {
        $baseName = [System.IO.Path]::GetFileNameWithoutExtension($file.Name)
        $normalized = ($baseName -replace '^\d{4}-\d{2}-\d{2}\s*-\s*', '') -replace '[\/\\:*?"<>|]+', ' ' -replace '\s+', ' '
        $normalized = $normalized.Trim().ToLowerInvariant()
        if (-not $index.ContainsKey($normalized)) {
            $index[$normalized] = $file.FullName
        }
    }

    return $index
}

function Get-MorningBriefDateWindows {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Config
    )

    $now = Get-Date
    [PSCustomObject]@{
        RecentStart = $now.AddDays(-1 * [int]$Config.MorningBriefRecentDays)
        RecentEnd   = $now
        HotStart    = $now.AddDays(-1 * [int]$Config.MorningBriefHotLookbackDays)
        HotEnd      = $now.AddDays(-1 * ([int]$Config.MorningBriefRecentDays + 1))
    }
}

function Get-MorningBriefAllCategories {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Config
    )

    $categories = New-Object System.Collections.Generic.List[string]
    foreach ($domain in @($Config.MorningBriefDomains)) {
        foreach ($category in @($domain.categories)) {
            if ($categories -notcontains $category) {
                $categories.Add([string]$category) | Out-Null
            }
        }
    }

    return @($categories.ToArray())
}

function Invoke-MorningBriefJsonRequest {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Url,

        [hashtable]$Headers
    )

    $effectiveHeaders = @{}
    if ($Headers) {
        foreach ($key in $Headers.Keys) {
            $effectiveHeaders[$key] = [string]$Headers[$key]
        }
    }
    if (-not $effectiveHeaders.ContainsKey('User-Agent')) {
        $effectiveHeaders['User-Agent'] = 'PaperPilot/1.0'
    }

    try {
        return Invoke-RestMethod -Uri $Url -Headers $effectiveHeaders -Method GET -TimeoutSec 30
    }
    catch {
        $pythonCommand = Get-PythonCommand
        if (-not $pythonCommand) {
            throw
        }

        $headerJson = if ($effectiveHeaders.Count -gt 0) { ($effectiveHeaders | ConvertTo-Json -Compress) } else { '{}' }
        $headerBytes = [System.Text.Encoding]::UTF8.GetBytes($headerJson)
        $headerBase64 = [Convert]::ToBase64String($headerBytes)
        $pythonScript = @'
import base64
import json
import sys
import urllib.request

url = sys.argv[1]
headers = json.loads(base64.b64decode(sys.argv[2]).decode("utf-8"))
request = urllib.request.Request(url, headers=headers)
with urllib.request.urlopen(request, timeout=30) as response:
    data = response.read().decode("utf-8")
sys.stdout.write(data)
'@

        $payload = $pythonScript | & $pythonCommand - $Url $headerBase64
        if ($LASTEXITCODE -ne 0) {
            throw "Python JSON fetch failed with exit code $LASTEXITCODE"
        }

        $joined = [string]::Join([Environment]::NewLine, @($payload))
        return $joined | ConvertFrom-Json
    }
}

function Get-MorningBriefMatchedDomain {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Title,

        [Parameter(Mandatory)]
        [string]$Abstract,

        [string[]]$Categories,

        [Parameter(Mandatory)]
        [pscustomobject]$Config
    )

    $combinedText = ("$Title $Abstract").ToLowerInvariant()
    $best = $null
    foreach ($domain in @($Config.MorningBriefDomains)) {
        $score = 0.0
        foreach ($keyword in @($domain.keywords)) {
            $escaped = [regex]::Escape($keyword.ToLowerInvariant())
            if ($combinedText -match $escaped) {
                $score += 1.0
            }
        }
        foreach ($category in @($domain.categories)) {
            if ($Categories -and ($Categories -contains $category)) {
                $score += 1.0
            }
        }
        $score += [double]$domain.priority

        if ($null -eq $best -or $score -gt $best.score) {
            $best = [PSCustomObject]@{
                name = $domain.name
                score = $score
                priority = $domain.priority
                keywords = @($domain.keywords)
            }
        }
    }

    return $best
}

function Get-MorningBriefQualityScore {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Title,

        [Parameter(Mandatory)]
        [string]$Abstract
    )

    $text = ("$Title $Abstract").ToLowerInvariant()
    $score = 0.0

    foreach ($pattern in @('state-of-the-art', '\bsota\b', 'outperform', 'surpass', 'novel', 'first', 'new benchmark')) {
        if ($text -match $pattern) {
            $score += 0.6
        }
    }
    foreach ($pattern in @('framework', 'architecture', 'pipeline', 'dataset', 'benchmark', 'ablation', 'scal')) {
        if ($text -match $pattern) {
            $score += 0.3
        }
    }
    if ($text -match '\b\d+(\.\d+)?%') {
        $score += 0.4
    }

    return [math]::Min(3.0, [math]::Round($score, 2))
}

function Get-MorningBriefPaperScore {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Paper,

        [Parameter(Mandatory)]
        [pscustomobject]$DomainMatch
    )

    $published = Get-Date
    try {
        $published = [datetime]$Paper.published
    }
    catch {
        $published = Get-Date
    }

    $ageDays = [math]::Max(0, [int]((Get-Date) - $published).TotalDays)
    $recencyScore = if ($ageDays -le 30) { 3.0 } elseif ($ageDays -le 90) { 2.0 } elseif ($ageDays -le 180) { 1.0 } else { 0.0 }

    $titleText = ([string]$Paper.title).ToLowerInvariant()
    $summaryText = ([string]$Paper.abstract).ToLowerInvariant()

    $titleKeywordScore = 0.0
    $summaryKeywordScore = 0.0
    foreach ($keyword in @($DomainMatch.keywords)) {
        $escaped = [regex]::Escape($keyword.ToLowerInvariant())
        if ($titleText -match $escaped) {
            $titleKeywordScore += 0.5
        }
        if ($summaryText -match $escaped) {
            $summaryKeywordScore += 0.3
        }
    }
    $relevanceRaw = [math]::Min(3.0, $DomainMatch.score + $titleKeywordScore + $summaryKeywordScore)

    $influential = 0.0
    if ($Paper.PSObject.Properties.Name -contains 'influential_citation_count' -and $Paper.influential_citation_count) {
        $influential = [double]$Paper.influential_citation_count
    }
    $citationCount = 0.0
    if ($Paper.PSObject.Properties.Name -contains 'citation_count' -and $Paper.citation_count) {
        $citationCount = [double]$Paper.citation_count
    }
    $popularityRaw = [math]::Min(3.0, ($influential / 100.0) * 3.0)
    if ($popularityRaw -lt 0.5 -and $citationCount -gt 0) {
        $popularityRaw = [math]::Min(3.0, ($citationCount / 300.0) * 3.0)
    }

    $qualityRaw = Get-MorningBriefQualityScore -Title ([string]$Paper.title) -Abstract ([string]$Paper.abstract)
    $isHotPaper = $influential -ge 50
    $weights = if ($isHotPaper) {
        @{ relevance = 0.35; recency = 0.10; popularity = 0.45; quality = 0.10 }
    }
    else {
        @{ relevance = 0.40; recency = 0.20; popularity = 0.30; quality = 0.10 }
    }

    $total = ($relevanceRaw * $weights.relevance) + ($recencyScore * $weights.recency) + ($popularityRaw * $weights.popularity) + ($qualityRaw * $weights.quality)

    return [PSCustomObject]@{
        total = [math]::Round($total, 2)
        domain = [math]::Round($relevanceRaw, 2)
        recency = [math]::Round($recencyScore, 2)
        popularity = [math]::Round($popularityRaw, 2)
        quality = [math]::Round($qualityRaw, 2)
        title_keyword = [math]::Round($titleKeywordScore, 2)
        summary_keyword = [math]::Round($summaryKeywordScore, 2)
    }
}

function Convert-ArxivEntryToMorningBriefPaper {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        $Entry,

        [Parameter(Mandatory)]
        [pscustomobject]$Config,

        [Parameter(Mandatory)]
        [hashtable]$ExistingNotes
    )

    $title = ((Get-XmlNodeText -Node $Entry.title) -replace '\s+', ' ').Trim()
    $abstract = ((Get-XmlNodeText -Node $Entry.summary) -replace '\s+', ' ').Trim()
    $urlText = [string](Get-XmlNodeText -Node $Entry.id)
    $arxivId = Get-ArxivIdFromText -Text $urlText
    if (-not $arxivId) {
        return $null
    }

    $categories = @()
    foreach ($categoryNode in @($Entry.category)) {
        $term = Get-XmlAttributeValue -Node $categoryNode -AttributeName 'term'
        if ($term) {
            $categories += [string]$term
        }
    }

    $domainMatch = Get-MorningBriefMatchedDomain -Title $title -Abstract $abstract -Categories $categories -Config $Config
    if ($null -eq $domainMatch) {
        return $null
    }

    $pdfUrl = $null
    foreach ($link in @($Entry.link)) {
        $linkTitle = Get-XmlAttributeValue -Node $link -AttributeName 'title'
        $linkType = Get-XmlAttributeValue -Node $link -AttributeName 'type'
        $linkHref = Get-XmlAttributeValue -Node $link -AttributeName 'href'
        if ($linkTitle -eq 'pdf' -or $linkType -eq 'application/pdf') {
            $pdfUrl = $linkHref
            break
        }
    }
    if (-not $pdfUrl) {
        $pdfUrl = "https://arxiv.org/pdf/$arxivId.pdf"
    }

    $authors = @()
    foreach ($authorNode in @($Entry.author)) {
        $authors += [string](Get-XmlNodeText -Node $authorNode.name)
    }

    $publishedDate = if ($Entry.published) { ([datetime]$Entry.published).ToString('yyyy-MM-dd') } else { $null }
    $normalizedTitle = ($title -replace '[\/\\:*?"<>|]+', ' ' -replace '\s+', ' ').Trim().ToLowerInvariant()
    $existingNotePath = $null
    if ($ExistingNotes.ContainsKey($normalizedTitle)) {
        $existingNotePath = $ExistingNotes[$normalizedTitle]
    }

    $paper = [PSCustomObject]@{
        data_source = 'arxiv_recent'
        arxiv_id = $arxivId
        title = $title
        authors = ($authors -join ', ')
        abstract = $abstract
        published = $publishedDate
        url = $urlText
        pdf_url = $pdfUrl
        matched_domain = $domainMatch.name
        matched_categories = @($categories)
        citation_count = 0
        influential_citation_count = 0
        existing_note_path = $existingNotePath
    }
    $paper | Add-Member -NotePropertyName score -NotePropertyValue (Get-MorningBriefPaperScore -Paper $paper -DomainMatch $domainMatch) -Force
    return $paper
}

function Search-MorningBriefArxivRecent {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Config,

        [Parameter(Mandatory)]
        [hashtable]$ExistingNotes
    )

    $windows = Get-MorningBriefDateWindows -Config $Config
    $categoryParts = foreach ($category in (Get-MorningBriefAllCategories -Config $Config)) { "cat:$category" }
    $categoryQuery = ($categoryParts -join '+OR+')
    $dateQuery = "submittedDate:[{0}0000+TO+{1}2359]" -f $windows.RecentStart.ToString('yyyyMMdd'), $windows.RecentEnd.ToString('yyyyMMdd')
    $fullQuery = "($categoryQuery)+AND+$dateQuery"
    $escapedQuery = [uri]::EscapeDataString($fullQuery).Replace('%3A', ':').Replace('%2B', '+').Replace('%5B', '[').Replace('%5D', ']').Replace('%28', '(').Replace('%29', ')')
    $url = "https://export.arxiv.org/api/query?search_query=$escapedQuery&max_results=$($Config.MorningBriefArxivMaxResults)&sortBy=submittedDate&sortOrder=descending"
    try {
        $feed = Get-ArxivApiFeed -Url $url
    }
    catch {
        return @()
    }

    $items = New-Object System.Collections.Generic.List[object]
    foreach ($entry in @($feed.feed.entry)) {
        $paper = Convert-ArxivEntryToMorningBriefPaper -Entry $entry -Config $Config -ExistingNotes $ExistingNotes
        if ($paper) {
            $items.Add($paper) | Out-Null
        }
    }

    return @($items.ToArray())
}

function Get-SemanticScholarApiKey {
    [CmdletBinding()]
    param()

    if ($env:SEMANTIC_SCHOLAR_API_KEY) {
        return [string]$env:SEMANTIC_SCHOLAR_API_KEY
    }

    return $null
}

function Convert-SemanticScholarPaperToMorningBriefPaper {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Paper,

        [Parameter(Mandatory)]
        [pscustomobject]$Domain,

        [Parameter(Mandatory)]
        [pscustomobject]$Config,

        [Parameter(Mandatory)]
        [hashtable]$ExistingNotes
    )

    if (-not $Paper.title -or -not $Paper.abstract) {
        return $null
    }

    $paperUrl = if ($Paper.url) { [string]$Paper.url } else { $null }
    $arxivId = $null
    if ($Paper.PSObject.Properties.Name -contains 'externalIds' -and $Paper.externalIds) {
        if ($Paper.externalIds.PSObject.Properties.Name -contains 'ArXiv' -and $Paper.externalIds.ArXiv) {
            $arxivId = [string]$Paper.externalIds.ArXiv
        }
    }
    if (-not $arxivId -and $paperUrl) {
        $arxivId = Get-ArxivIdFromText -Text $paperUrl
    }

    $pdfUrl = if ($arxivId) { "https://arxiv.org/pdf/$arxivId.pdf" } else { $paperUrl }
    $authors = @()
    foreach ($author in @($Paper.authors)) {
        if ($author.name) {
            $authors += [string]$author.name
        }
    }

    $publishedDate = $null
    if ($Paper.publicationDate) {
        try {
            $publishedDate = ([datetime]$Paper.publicationDate).ToString('yyyy-MM-dd')
        }
        catch {
            $publishedDate = [string]$Paper.publicationDate
        }
    }

    $normalizedTitle = (([string]$Paper.title) -replace '[\/\\:*?"<>|]+', ' ' -replace '\s+', ' ').Trim().ToLowerInvariant()
    $existingNotePath = $null
    if ($ExistingNotes.ContainsKey($normalizedTitle)) {
        $existingNotePath = $ExistingNotes[$normalizedTitle]
    }

    $domainMatch = Get-MorningBriefMatchedDomain -Title ([string]$Paper.title) -Abstract ([string]$Paper.abstract) -Categories @() -Config $Config
    if ($null -eq $domainMatch) {
        $domainMatch = [PSCustomObject]@{
            name = $Domain.name
            score = [double]$Domain.priority
            priority = $Domain.priority
            keywords = @($Domain.keywords)
        }
    }

    $result = [PSCustomObject]@{
        data_source = 'semantic_scholar_hot'
        arxiv_id = $arxivId
        title = [string]$Paper.title
        authors = ($authors -join ', ')
        abstract = [string]$Paper.abstract
        published = $publishedDate
        url = $paperUrl
        pdf_url = $pdfUrl
        matched_domain = $domainMatch.name
        matched_categories = @()
        citation_count = if ($Paper.citationCount) { [int]$Paper.citationCount } else { 0 }
        influential_citation_count = if ($Paper.influentialCitationCount) { [int]$Paper.influentialCitationCount } else { 0 }
        existing_note_path = $existingNotePath
    }
    $result | Add-Member -NotePropertyName score -NotePropertyValue (Get-MorningBriefPaperScore -Paper $result -DomainMatch $domainMatch) -Force
    return $result
}

function Search-MorningBriefSemanticScholarHot {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Config,

        [Parameter(Mandatory)]
        [hashtable]$ExistingNotes
    )

    $windows = Get-MorningBriefDateWindows -Config $Config
    $apiKey = Get-SemanticScholarApiKey
    $headers = @{ 'User-Agent' = 'PaperPilot/1.0' }
    if ($apiKey) {
        $headers['x-api-key'] = $apiKey
    }

    $items = New-Object System.Collections.Generic.List[object]
    foreach ($domain in @($Config.MorningBriefDomains)) {
        $keywords = @($domain.keywords | Select-Object -First 4)
        if ($keywords.Count -eq 0) {
            continue
        }
        $query = ($keywords -join ' ')
        $params = @{
            query = $query
            publicationDateOrYear = ('{0}:{1}' -f $windows.HotStart.ToString('yyyy-MM-dd'), $windows.HotEnd.ToString('yyyy-MM-dd'))
            limit = $Config.MorningBriefS2LimitPerDomain
            fields = 'title,abstract,publicationDate,citationCount,influentialCitationCount,url,authors,externalIds'
        }
        $queryString = ($params.GetEnumerator() | ForEach-Object { '{0}={1}' -f [uri]::EscapeDataString([string]$_.Key), [uri]::EscapeDataString([string]$_.Value) }) -join '&'
        $url = "https://api.semanticscholar.org/graph/v1/paper/search?$queryString"

        $attempt = 0
        while ($attempt -lt 2) {
            try {
                $response = Invoke-MorningBriefJsonRequest -Url $url -Headers $headers
                foreach ($paper in @($response.data)) {
                    $converted = Convert-SemanticScholarPaperToMorningBriefPaper -Paper $paper -Domain $domain -Config $Config -ExistingNotes $ExistingNotes
                    if ($converted) {
                        $items.Add($converted) | Out-Null
                    }
                }
                break
            }
            catch {
                $attempt += 1
                $message = [string]$_.Exception.Message
                if ($attempt -ge 2) {
                    break
                }
                if ($message -match '429|Too Many Requests') {
                    Start-Sleep -Seconds ([int]$Config.MorningBriefS2RateLimitWaitSeconds)
                }
                else {
                    Start-Sleep -Seconds 2
                }
            }
        }

        Start-Sleep -Seconds ([int]$Config.MorningBriefS2RequestIntervalSeconds)
    }

    return @($items.ToArray())
}

function Merge-MorningBriefPaperCandidates {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Papers
    )

    $merged = @{}
    foreach ($paper in $Papers) {
        $key = if ($paper.arxiv_id) {
            "arxiv:$($paper.arxiv_id)"
        }
        else {
            'title:' + ((([string]$paper.title) -replace '[\/\\:*?"<>|]+', ' ' -replace '\s+', ' ').Trim().ToLowerInvariant())
        }

        if (-not $merged.ContainsKey($key)) {
            $merged[$key] = $paper
            continue
        }

        $existing = $merged[$key]
        if (($paper.score.total -gt $existing.score.total) -or (($paper.data_source -eq 'semantic_scholar_hot') -and ($existing.data_source -ne 'semantic_scholar_hot'))) {
            if (-not $paper.existing_note_path -and $existing.existing_note_path) {
                $paper.existing_note_path = $existing.existing_note_path
            }
            if ((-not $paper.pdf_url) -and $existing.pdf_url) {
                $paper.pdf_url = $existing.pdf_url
            }
            $merged[$key] = $paper
        }
        else {
            if ((-not $existing.existing_note_path) -and $paper.existing_note_path) {
                $existing.existing_note_path = $paper.existing_note_path
            }
            if ((-not $existing.pdf_url) -and $paper.pdf_url) {
                $existing.pdf_url = $paper.pdf_url
            }
        }
    }

    return @($merged.Values)
}

function Search-MorningBriefPapers {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Config
    )

    $existingNotes = Get-MorningBriefExistingNotesIndex -Config $Config
    $arxivPapers = @()
    $hotPapers = @()

    try {
        $arxivPapers = @(Search-MorningBriefArxivRecent -Config $Config -ExistingNotes $existingNotes)
    }
    catch {
        $arxivPapers = @()
    }

    try {
        $hotPapers = @(Search-MorningBriefSemanticScholarHot -Config $Config -ExistingNotes $existingNotes)
    }
    catch {
        $hotPapers = @()
    }

    $merged = @(Merge-MorningBriefPaperCandidates -Papers @($arxivPapers + $hotPapers))

    return @($merged | Sort-Object { $_.score.total } -Descending | Select-Object -First $Config.MorningBriefTopN)
}

function Get-MorningBriefInputTemplate {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object[]]$Papers,

        [Parameter(Mandatory)]
        [pscustomobject]$Config
    )

    $date = Get-Date -Format 'yyyy-MM-dd'
    return [PSCustomObject]@{
        brief = [PSCustomObject]@{
            date = $date
            note_path = Get-MorningBriefNotePath -Config $Config -Date $date
            source_summary = 'arXiv recent 30 days + Semantic Scholar hot papers from the last year'
        }
        papers = @($Papers)
        summary = [PSCustomObject]@{
            overview = ''
            trends = ''
            reading_order = ''
        }
        tags = @('#morning-brief', '#ai', '#paper-radar')
    }
}

function Test-MorningBriefInput {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$InputObject
    )

    $errors = New-Object System.Collections.Generic.List[string]
    if ($InputObject.PSObject.Properties.Name -notcontains 'brief') {
        $errors.Add('Missing root object: brief') | Out-Null
    }
    if ($InputObject.PSObject.Properties.Name -notcontains 'papers') {
        $errors.Add('Missing root object: papers') | Out-Null
    }
    if ($InputObject.PSObject.Properties.Name -notcontains 'summary') {
        $errors.Add('Missing root object: summary') | Out-Null
    }
    if ($errors.Count -gt 0) {
        return $errors
    }

    $brief = $InputObject.brief
    foreach ($required in @('date', 'note_path', 'source_summary')) {
        if ($brief.PSObject.Properties.Name -notcontains $required -or [string]::IsNullOrWhiteSpace([string]$brief.$required)) {
            $errors.Add("Missing brief field: $required") | Out-Null
        }
    }

    $summary = $InputObject.summary
    foreach ($required in Get-MorningBriefRequiredSummaryFieldNames) {
        if ($summary.PSObject.Properties.Name -notcontains $required -or [string]::IsNullOrWhiteSpace([string]$summary.$required)) {
            $errors.Add("Missing summary field: $required") | Out-Null
        }
    }

    $papers = @($InputObject.papers)
    if ($papers.Count -eq 0) {
        $errors.Add('Paper list is empty') | Out-Null
    }
    foreach ($paper in $papers) {
        foreach ($required in @('title', 'authors', 'abstract', 'published', 'url', 'pdf_url', 'matched_domain', 'score')) {
            if ($paper.PSObject.Properties.Name -notcontains $required -or [string]::IsNullOrWhiteSpace([string]$paper.$required)) {
                $errors.Add("Missing paper field: $required") | Out-Null
            }
        }
    }

    return $errors
}

function New-MorningBriefMarkdown {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$InputObject
    )

    $errors = @(Test-MorningBriefInput -InputObject $InputObject)
    if ($errors.Count -gt 0) {
        throw ('Invalid morning brief input: ' + ($errors -join '; '))
    }

    $labels = Get-MorningBriefLabels
    $brief = $InputObject.brief
    $summary = $InputObject.summary
    $papers = @($InputObject.papers)
    $tags = @($InputObject.tags)
    if ($tags.Count -eq 0) {
        $tags = @('#morning-brief', '#ai', '#paper-radar')
    }

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('---') | Out-Null
    $lines.Add("date: `"$($brief.date)`"") | Out-Null
    $lines.Add('type: "morning-brief"') | Out-Null
    $lines.Add('tags:') | Out-Null
    foreach ($tag in $tags) {
        $lines.Add("  - $tag") | Out-Null
    }
    $lines.Add('---') | Out-Null
    $lines.Add('') | Out-Null
    $lines.Add("# $($brief.date) $($labels.title_suffix)") | Out-Null
    $lines.Add('') | Out-Null
    $lines.Add("- $($labels.source_summary): $($brief.source_summary)") | Out-Null
    $lines.Add("- $($labels.paper_count): $($papers.Count)") | Out-Null
    $lines.Add('') | Out-Null
    $lines.Add("## $($labels.overview)") | Out-Null
    $lines.Add([string]$summary.overview) | Out-Null
    $lines.Add('') | Out-Null
    $lines.Add("## $($labels.trends)") | Out-Null
    $lines.Add([string]$summary.trends) | Out-Null
    $lines.Add('') | Out-Null
    $lines.Add("## $($labels.reading_order)") | Out-Null
    $lines.Add([string]$summary.reading_order) | Out-Null
    $lines.Add('') | Out-Null
    $lines.Add("## $($labels.paper_list)") | Out-Null
    $lines.Add('') | Out-Null

    $rank = 1
    foreach ($paper in $papers) {
        $existingNoteText = '--'
        if ($paper.PSObject.Properties.Name -contains 'existing_note_path' -and $paper.existing_note_path) {
            $existingBaseName = [System.IO.Path]::GetFileNameWithoutExtension([string]$paper.existing_note_path)
            $existingNoteText = "[[$existingBaseName|$($labels.existing_note_link)]]"
        }

        $popularityScore = if ($paper.score.PSObject.Properties.Name -contains 'popularity') { $paper.score.popularity } else { '--' }
        $qualityScore = if ($paper.score.PSObject.Properties.Name -contains 'quality') { $paper.score.quality } else { '--' }
        $scoreLine = "- $($labels.score): $($paper.score.total) (relevance $($paper.score.domain) / recency $($paper.score.recency) / popularity $popularityScore / quality $qualityScore)"
        $linkLine = "- $($labels.links): [arXiv]($($paper.url)) / [PDF]($($paper.pdf_url))"
        $existingNoteLine = "- $($labels.existing_note): $existingNoteText"

        $lines.Add("### $rank. $($paper.title)") | Out-Null
        $lines.Add("- $($labels.authors): $($paper.authors)") | Out-Null
        $lines.Add("- $($labels.published): $($paper.published)") | Out-Null
        $lines.Add("- $($labels.domain): $($paper.matched_domain)") | Out-Null
        $lines.Add($scoreLine) | Out-Null
        $lines.Add($linkLine) | Out-Null
        $lines.Add($existingNoteLine) | Out-Null
        $lines.Add('') | Out-Null
        $lines.Add("**$($labels.abstract_glance)**: $($paper.abstract)") | Out-Null
        $lines.Add('') | Out-Null
        $lines.Add('---') | Out-Null
        $lines.Add('') | Out-Null
        $rank += 1
    }

    $lines.Add('## Tags') | Out-Null
    $lines.Add(($tags -join ' ')) | Out-Null

    return ($lines -join "`r`n")
}

function Test-MorningBriefMarkdown {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Markdown
    )

    $labels = Get-MorningBriefLabels
    $errors = New-Object System.Collections.Generic.List[string]
    $normalizedMarkdown = $Markdown -replace "`r`n", "`n" -replace "`r", "`n"
    if ($normalizedMarkdown -notmatch '(?ms)^---\n.+?\n---\n') {
        $errors.Add('Missing YAML frontmatter') | Out-Null
    }
    if ($normalizedMarkdown -notmatch ("(?m)^# .+" + [regex]::Escape($labels.title_suffix) + '$')) {
        $errors.Add('Missing morning brief title') | Out-Null
    }
    foreach ($sectionName in Get-MorningBriefRequiredSections) {
        if ($normalizedMarkdown -notmatch ("(?m)^## " + [regex]::Escape($sectionName) + '$')) {
            $errors.Add("Missing section: $sectionName") | Out-Null
        }
    }
    if ($normalizedMarkdown -notmatch '(?m)^## Tags$') {
        $errors.Add('Missing Tags section') | Out-Null
    }

    return $errors
}

Export-ModuleMember -Function *
