Set-StrictMode -Version Latest

function Get-ResearchVaultRoot {
    [CmdletBinding()]
    param()

    if ($env:PAPERPILOT_VAULT_ROOT) {
        return [string]$env:PAPERPILOT_VAULT_ROOT
    }

    $folderName = ([string][char]0x8BBA) + ([string][char]0x6587)
    $documentsPath = [Environment]::GetFolderPath([Environment+SpecialFolder]::MyDocuments)
    return Join-Path (Join-Path $documentsPath $folderName) 'AI Research Vault'
}

function Get-DefaultAutomationConfig {
    [CmdletBinding()]
    param()

    $vaultRoot = Get-ResearchVaultRoot
    $repoRoot = Split-Path -Parent $PSScriptRoot
    $stateRoot = Join-Path $repoRoot 'state'
    $secretsRoot = Join-Path $repoRoot '.secrets'

    [PSCustomObject]@{
        VaultRoot             = $vaultRoot
        QueueBibPath          = Join-Path $vaultRoot 'Papers\_queue\paper_queue.bib'
        ReadStatePath         = Join-Path $vaultRoot 'Papers\_state\read_papers.json'
        DailyNoteDirectory    = Join-Path $vaultRoot 'Papers\Daily'
        PendingSyncPath       = Join-Path $stateRoot 'pending_zotero_sync.json'
        WorkingStateDirectory = $stateRoot
        WorkingAssetDirectory = Join-Path $stateRoot '_assets'
        SecretsPath           = Join-Path $secretsRoot 'zotero.env'
        QueueCollectionName   = 'Codex Daily Paper Queue'
        TopicCollections      = @('AI-ML', 'Embodied AI', 'Robotics', 'VLA-Agents', 'World Models', 'Other')
        ArxivCategories       = @('cs.AI', 'cs.LG', 'cs.RO', 'cs.CV', 'cs.CL')
        ArxivKeywordRegex     = '(?i)\bartificial intelligence\b|\bmachine learning\b|\brobotics?\b|\bembodied\b|vision-language-action|\bvla\b|\bworld model\b|\brobot learning\b|\bautonomous agent\b|\bagentic\b'
    }
}

function Read-EnvFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Missing env file: $Path"
    }

    $values = @{}
    foreach ($line in Get-Content -LiteralPath $Path) {
        if ($line -match '^\s*#') { continue }
        if ($line -match '^\s*$') { continue }
        if ($line -match '^([^=]+)=(.*)$') {
            $values[$matches[1].Trim()] = $matches[2].Trim()
        }
    }

    return $values
}

function Write-Utf8NoBomFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$Content
    )

    $parent = Split-Path -Parent $Path
    if ($parent) {
        New-Item -ItemType Directory -Force -Path $parent | Out-Null
    }

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $utf8NoBom)
}

function Read-Utf8TextFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        throw "Missing file: $Path"
    }

    $utf8 = New-Object System.Text.UTF8Encoding($false)
    return [System.IO.File]::ReadAllText($Path, $utf8)
}

function Read-JsonFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        $DefaultValue
    )

    if (-not (Test-Path -LiteralPath $Path)) {
        return $DefaultValue
    }

    $raw = Read-Utf8TextFile -Path $Path
    if ([string]::IsNullOrWhiteSpace($raw)) {
        return $DefaultValue
    }

    return $raw | ConvertFrom-Json
}

function Write-JsonFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        $Data
    )

    $json = $null
    if ($Data -is [System.Collections.IEnumerable] -and -not ($Data -is [string]) -and -not ($Data -is [hashtable]) -and -not ($Data -is [pscustomobject])) {
        $items = @($Data)
        if ($items.Count -eq 0) {
            $json = '[]'
        }
        elseif ($items.Count -eq 1) {
            $single = $items[0] | ConvertTo-Json -Depth 20
            $json = "[`n$single`n]"
        }
        else {
            $json = $items | ConvertTo-Json -Depth 20
        }
    }
    else {
        $json = $Data | ConvertTo-Json -Depth 20
    }

    Write-Utf8NoBomFile -Path $Path -Content $json
}

function Get-ArxivIdFromText {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [string]$Text
    )

    if ([string]::IsNullOrWhiteSpace($Text)) {
        return $null
    }

    if ($Text -match '(?i)arxiv[:\s/]*([0-9]{4}\.[0-9]{4,5})(v\d+)?') {
        return $matches[1]
    }

    if ($Text -match '(?i)\b([0-9]{4}\.[0-9]{4,5})(v\d+)?\b') {
        return $matches[1]
    }

    return $null
}

function ConvertTo-FlatObjectArray {
    [CmdletBinding()]
    param(
        [Parameter()]
        $InputObject
    )

    if ($null -eq $InputObject) {
        return @()
    }

    if ($InputObject -is [System.Array] -and $InputObject.Count -eq 1 -and $InputObject[0] -is [System.Array]) {
        return @($InputObject[0])
    }

    return @($InputObject)
}

function Read-ObjectArrayFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $raw = Read-JsonFile -Path $Path -DefaultValue @()
    return @(ConvertTo-FlatObjectArray -InputObject $raw | Where-Object { $null -ne $_ })
}

function Get-XmlNodeText {
    [CmdletBinding()]
    param(
        [Parameter()]
        $Node
    )

    if ($null -eq $Node) {
        return $null
    }

    if ($Node -is [string]) {
        return [string]$Node
    }

    if ($Node.PSObject.Properties.Name -contains '#text' -and $Node.'#text') {
        return [string]$Node.'#text'
    }

    return [string]$Node
}

function Get-XmlAttributeValue {
    [CmdletBinding()]
    param(
        [Parameter()]
        $Node,

        [Parameter(Mandatory)]
        [string]$AttributeName
    )

    if ($null -eq $Node) {
        return $null
    }

    if ($Node -is [System.Xml.XmlElement]) {
        $value = $Node.GetAttribute($AttributeName)
        if (-not [string]::IsNullOrEmpty($value)) {
            return $value
        }
    }

    if ($Node.PSObject.Properties.Name -contains $AttributeName) {
        $value = $Node.$AttributeName
        if ($null -ne $value) {
            return [string]$value
        }
    }

    return $null
}

function Get-PythonCommand {
    [CmdletBinding()]
    param()

    $python = Get-Command python -ErrorAction SilentlyContinue
    if ($python) {
        return $python.Source
    }

    $py = Get-Command py -ErrorAction SilentlyContinue
    if ($py) {
        return $py.Source
    }

    return $null
}

function Get-WebContent {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Url
    )

    $headers = @{ 'User-Agent' = 'PaperPilot/1.0' }

    try {
        $response = Invoke-WebRequest -Uri $Url -UseBasicParsing -Headers $headers
        return [string]$response.Content
    }
    catch {
        $pythonCommand = Get-PythonCommand
        if (-not $pythonCommand) {
            throw
        }

        $pythonScript = @'
import sys
import urllib.request

url = sys.argv[1]
request = urllib.request.Request(url, headers={"User-Agent": "PaperPilot/1.0"})
with urllib.request.urlopen(request, timeout=60) as response:
    data = response.read()
sys.stdout.buffer.write(data)
'@

        try {
            $content = $pythonScript | & $pythonCommand - $Url
            if ($LASTEXITCODE -ne 0) {
                throw "Python web fetch failed with exit code $LASTEXITCODE"
            }

            return [string]::Join([Environment]::NewLine, @($content))
        }
        catch {
            throw "Failed to fetch URL via PowerShell and Python fallback: $Url. $($_.Exception.Message)"
        }
    }
}

function Save-WebFile {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Url,

        [Parameter(Mandatory)]
        [string]$DestinationPath
    )

    $headers = @{ 'User-Agent' = 'PaperPilot/1.0' }

    try {
        Invoke-WebRequest -Uri $Url -OutFile $DestinationPath -UseBasicParsing -Headers $headers
        return
    }
    catch {
        $pythonCommand = Get-PythonCommand
        if (-not $pythonCommand) {
            throw
        }

        $pythonScript = @'
import sys
import urllib.request

url = sys.argv[1]
destination = sys.argv[2]
request = urllib.request.Request(url, headers={"User-Agent": "PaperPilot/1.0"})
with urllib.request.urlopen(request, timeout=120) as response, open(destination, "wb") as handle:
    while True:
        chunk = response.read(1024 * 1024)
        if not chunk:
            break
        handle.write(chunk)
'@

        try {
            $null = $pythonScript | & $pythonCommand - $Url $DestinationPath
            if ($LASTEXITCODE -ne 0) {
                throw "Python file download failed with exit code $LASTEXITCODE"
            }
        }
        catch {
            throw "Failed to download URL via PowerShell and Python fallback: $Url. $($_.Exception.Message)"
        }
    }
}

function Get-RequiredNoteSections {
    [CmdletBinding()]
    param()

    return @(
        (([string][char]0x4E00) + [char]0x53E5 + [char]0x8BDD + [char]0x603B + [char]0x7ED3)
        (([string][char]0x8FD9) + [char]0x7BC7 + [char]0x8BBA + [char]0x6587 + [char]0x5728 + [char]0x89E3 + [char]0x51B3 + [char]0x4EC0 + [char]0x4E48 + [char]0x95EE + [char]0x9898)
        (([string][char]0x6838) + [char]0x5FC3 + [char]0x8D21 + [char]0x732E)
        (([string][char]0x65B9) + [char]0x6CD5 + [char]0x62C6 + [char]0x89E3)
        (([string][char]0x5B9E) + [char]0x9A8C + [char]0x8BBE + [char]0x8BA1 + [char]0x4E0E + [char]0x8BC1 + [char]0x636E)
        (([string][char]0x5173) + [char]0x952E + [char]0x7ED3 + [char]0x679C)
        (([string][char]0x5173) + [char]0x952E + [char]0x56FE + [char]0x8868)
        (([string][char]0x8FD9) + [char]0x7BC7 + [char]0x8BBA + [char]0x6587 + [char]0x5BF9 + [char]0x6211 + [char]0x6709 + [char]0x4EC0 + [char]0x4E48 + [char]0x4EF7 + [char]0x503C)
        (([string][char]0x5C40) + [char]0x9650 + [char]0x4E0E + [char]0x98CE + [char]0x9669)
        (([string][char]0x53EF) + [char]0x4EE5 + [char]0x7EE7 + [char]0x7EED + [char]0x8FFD + [char]0x7684 + [char]0x95EE + [char]0x9898)
    )
}

function Get-RequiredSummaryFieldNames {
    [CmdletBinding()]
    param()

    return @(
        'one_sentence'
        'problem'
        'contributions'
        'method'
        'evidence'
        'results'
        'value'
        'limitations'
        'follow_ups'
    )
}

function Get-DailyPaperInputTemplate {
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
            one_sentence  = ''
            problem       = ''
            contributions = ''
            method        = ''
            evidence      = ''
            results       = ''
            value         = ''
            limitations   = ''
            follow_ups    = ''
        }
        images = $images
        tags = @('#paper', '#ai', '#embodied-intelligence')
    }
}

function Test-DailyPaperInput {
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
    foreach ($fieldName in Get-RequiredSummaryFieldNames) {
        if ($summary.PSObject.Properties.Name -notcontains $fieldName -or [string]::IsNullOrWhiteSpace([string]$summary.$fieldName)) {
            $errors.Add("Missing summary field: $fieldName") | Out-Null
        }
    }

    return $errors
}

function Convert-AuthorsToDisplayText {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [string]$Authors
    )

    if ([string]::IsNullOrWhiteSpace($Authors)) {
        return ''
    }

    return (($Authors -split '\s+and\s+') | ForEach-Object { $_.Trim() }) -join ', '
}

function Convert-AuthorsToZoteroCreators {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [string]$Authors
    )

    $creators = New-Object System.Collections.Generic.List[object]
    if ([string]::IsNullOrWhiteSpace($Authors)) {
        return @()
    }

    foreach ($author in ($Authors -split '\s+and\s+')) {
        $trimmed = $author.Trim()
        if ([string]::IsNullOrWhiteSpace($trimmed)) { continue }

        $parts = $trimmed -split ',\s*', 2
        if ($parts.Count -eq 2) {
            $lastName = $parts[0].Trim()
            $firstName = $parts[1].Trim()
        }
        else {
            $nameParts = $trimmed -split '\s+'
            if ($nameParts.Count -gt 1) {
                $lastName = $nameParts[-1]
                $firstName = (($nameParts | Select-Object -SkipLast 1) -join ' ')
            }
            else {
                $lastName = $trimmed
                $firstName = ''
            }
        }

        $creators.Add([PSCustomObject]@{
            creatorType = 'author'
            firstName   = $firstName
            lastName    = $lastName
        }) | Out-Null
    }

    return @($creators)
}

function Convert-DailyPaperInputToRecord {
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

function New-DailyPaperMarkdown {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$InputObject
    )

    $errors = @(Test-DailyPaperInput -InputObject $InputObject)
    if ($errors.Count -gt 0) {
        throw ('Invalid daily paper input: ' + ($errors -join '; '))
    }

    $paper = $InputObject.paper
    $summary = $InputObject.summary
    $authorsText = Convert-AuthorsToDisplayText -Authors $paper.authors

    $zoteroIdText = ''
    if (-not [string]::IsNullOrWhiteSpace([string]$paper.zotero_key) -and -not [string]::IsNullOrWhiteSpace([string]$paper.arxiv_id)) {
        $zoteroIdText = "$($paper.zotero_key) / arXiv:$($paper.arxiv_id)"
    }
    elseif (-not [string]::IsNullOrWhiteSpace([string]$paper.zotero_key)) {
        $zoteroIdText = $paper.zotero_key
    }
    elseif (-not [string]::IsNullOrWhiteSpace([string]$paper.arxiv_id)) {
        $zoteroIdText = "arXiv:$($paper.arxiv_id)"
    }

    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add("# $($paper.title)") | Out-Null
    $lines.Add('') | Out-Null
    $lines.Add('## Metadata') | Out-Null
    $lines.Add("- Date: $($paper.read_date)") | Out-Null
    $lines.Add("- Source: $($paper.source)") | Out-Null
    $lines.Add("- Authors: $authorsText") | Out-Null
    $lines.Add("- Venue / arXiv: $($paper.venue_or_arxiv)") | Out-Null
    $lines.Add("- URL: $($paper.url)") | Out-Null
    $lines.Add("- Zotero Key / arXiv ID: $zoteroIdText") | Out-Null
    $lines.Add('- Status: Read') | Out-Null
    $lines.Add("- Topic Collection: $($paper.topic_collection)") | Out-Null
    $lines.Add("- Zotero Archive Status: $($paper.zotero_archive_status)") | Out-Null
    if ($paper.PSObject.Properties.Name -contains 'pdf_url' -and $paper.pdf_url) {
        $lines.Add("- PDF URL: $($paper.pdf_url)") | Out-Null
    }
    if ($paper.PSObject.Properties.Name -contains 'local_pdf_path' -and $paper.local_pdf_path) {
        $lines.Add("- Local PDF Path: $($paper.local_pdf_path)") | Out-Null
    }
    $lines.Add('') | Out-Null

    $sectionTitles = Get-RequiredNoteSections
    $orderedSections = @(
        [PSCustomObject]@{ title = $sectionTitles[0]; body = $summary.one_sentence }
        [PSCustomObject]@{ title = $sectionTitles[1]; body = $summary.problem }
        [PSCustomObject]@{ title = $sectionTitles[2]; body = $summary.contributions }
        [PSCustomObject]@{ title = $sectionTitles[3]; body = $summary.method }
        [PSCustomObject]@{ title = $sectionTitles[4]; body = $summary.evidence }
        [PSCustomObject]@{ title = $sectionTitles[5]; body = $summary.results }
        [PSCustomObject]@{ title = $sectionTitles[7]; body = $summary.value }
        [PSCustomObject]@{ title = $sectionTitles[8]; body = $summary.limitations }
        [PSCustomObject]@{ title = $sectionTitles[9]; body = $summary.follow_ups }
    )

    foreach ($section in $orderedSections[0..5]) {
        $lines.Add("## $($section.title)") | Out-Null
        $lines.Add([string]$section.body) | Out-Null
        $lines.Add('') | Out-Null
    }

    $lines.Add("## $($sectionTitles[6])") | Out-Null
    $imageLines = New-Object System.Collections.Generic.List[string]
    $images = @()
    if ($InputObject.PSObject.Properties.Name -contains 'images' -and $InputObject.images) {
        $images = @($InputObject.images)
    }

    if ($images.Count -eq 0) {
        $imageLines.Add((([string][char]0x672A) + [char]0x81EA + [char]0x52A8 + [char]0x63D0 + [char]0x53D6 + [char]0x5230 + [char]0x56FE + [char]0x7247 + [char]0xFF0C + [char]0x8BF7 + [char]0x56DE + [char]0x770B + [char]0x539F + [char]0x6587 + [char]0x56FE + [char]0x8868 + [char]0x3002)) | Out-Null
    }
    else {
        foreach ($image in $images) {
            $caption = if ($image.PSObject.Properties.Name -contains 'caption' -and $image.caption) { [string]$image.caption } else { (([string][char]0x8BF7) + [char]0x8865 + [char]0x5145 + [char]0x56FE + [char]0x6CE8 + [char]0x3002) }
            $relativePath = if ($image.PSObject.Properties.Name -contains 'relative_path' -and $image.relative_path) { [string]$image.relative_path } else { $null }
            $imageLines.Add("- $caption") | Out-Null
            if ($relativePath) {
                $imageLines.Add("![]($relativePath)") | Out-Null
            }
            $imageLines.Add('') | Out-Null
        }
    }

    foreach ($imageLine in $imageLines) {
        $lines.Add($imageLine) | Out-Null
    }

    foreach ($section in $orderedSections[6..8]) {
        $lines.Add("## $($section.title)") | Out-Null
        $lines.Add([string]$section.body) | Out-Null
        $lines.Add('') | Out-Null
    }

    $lines.Add('## Tags') | Out-Null
    $tags = @($InputObject.tags)
    if ($tags.Count -eq 0) {
        $tags = @('#paper', '#ai', '#embodied-intelligence')
    }
    $lines.Add(($tags -join ' ')) | Out-Null

    return ($lines -join "`r`n")
}

function Test-DailyPaperMarkdown {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Markdown
    )

    $errors = New-Object System.Collections.Generic.List[string]
    $normalizedMarkdown = $Markdown -replace "`r`n", "`n" -replace "`r", "`n"

    if ($normalizedMarkdown -notmatch '(?m)^# .+$') {
        $errors.Add('Missing H1 title') | Out-Null
    }
    if ($normalizedMarkdown -notmatch '(?m)^## Metadata$') {
        $errors.Add('Missing Metadata section') | Out-Null
    }
    foreach ($field in @('Date', 'Source', 'Authors', 'Venue / arXiv', 'URL', 'Zotero Key / arXiv ID', 'Status', 'Topic Collection', 'Zotero Archive Status')) {
        if ($normalizedMarkdown -notmatch ("(?m)^- " + [regex]::Escape($field) + ':')) {
            $errors.Add("Missing metadata field: $field") | Out-Null
        }
    }

    foreach ($sectionName in Get-RequiredNoteSections) {
        if ($normalizedMarkdown -notmatch ("(?m)^## " + [regex]::Escape($sectionName) + '$')) {
            $errors.Add("Missing section: $sectionName") | Out-Null
        }
    }

    if ($normalizedMarkdown -notmatch '(?m)^## Tags$') {
        $errors.Add('Missing Tags section') | Out-Null
    }

    return $errors
}

function Convert-BibTextToEntries {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$BibText
    )

    $entries = New-Object System.Collections.Generic.List[object]
    if ([string]::IsNullOrWhiteSpace($BibText)) {
        return $entries
    }

    $matches = [regex]::Matches($BibText, '(?ms)@(?<type>[A-Za-z]+)\s*\{\s*(?<citeKey>[^,]+)\s*,(?<body>.*?)\n\}')

    foreach ($match in $matches) {
        $body = $match.Groups['body'].Value
        $fieldMatches = [regex]::Matches($body, '(?ms)^\s*(?<name>[A-Za-z][A-Za-z0-9_-]*)\s*=\s*(?<value>\{(?:[^{}]|(?<open>\{)|(?<-open>\}))*\}|"(?:[^"\\]|\\.)*"|[^,\r\n]+)\s*,?\s*$')
        $fields = @{}

        foreach ($fieldMatch in $fieldMatches) {
            $name = $fieldMatch.Groups['name'].Value.ToLowerInvariant()
            $value = $fieldMatch.Groups['value'].Value.Trim()

            if (($value.StartsWith('{') -and $value.EndsWith('}')) -or ($value.StartsWith('"') -and $value.EndsWith('"'))) {
                $value = $value.Substring(1, $value.Length - 2)
            }

            $value = $value -replace '\{\{', '' -replace '\}\}', '' -replace '\{', '' -replace '\}', ''
            $fields[$name] = $value.Trim()
        }

        $url = $fields['url']
        if (-not $url -and $fields['doi']) {
            $url = "https://doi.org/$($fields['doi'])"
        }

        $abstract = $fields['abstract']
        $arxivId = Get-ArxivIdFromText -Text $fields['eprint']
        if (-not $arxivId) { $arxivId = Get-ArxivIdFromText -Text $fields['number'] }
        if (-not $arxivId) { $arxivId = Get-ArxivIdFromText -Text $fields['doi'] }
        if (-not $arxivId) { $arxivId = Get-ArxivIdFromText -Text $url }

        $entry = [PSCustomObject]@{
            EntryType    = $match.Groups['type'].Value
            CitationKey  = $match.Groups['citeKey'].Value.Trim()
            Title        = $fields['title']
            Authors      = $fields['author']
            Year         = $fields['year']
            Abstract     = $abstract
            Url          = $url
            DOI          = $fields['doi']
            Keywords     = $fields['keywords']
            File         = $fields['file']
            EPrint       = $fields['eprint']
            ArxivId      = $arxivId
            RawBody      = $body
            Fields       = $fields
        }

        $entries.Add($entry) | Out-Null
    }

    return $entries
}

function Get-ReadStateIndex {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object[]]$ReadState
    )

    $index = @{
        Titles   = New-Object System.Collections.Generic.HashSet[string] ([System.StringComparer]::OrdinalIgnoreCase)
        Urls     = New-Object System.Collections.Generic.HashSet[string] ([System.StringComparer]::OrdinalIgnoreCase)
        ArxivIds = New-Object System.Collections.Generic.HashSet[string] ([System.StringComparer]::OrdinalIgnoreCase)
        Keys     = New-Object System.Collections.Generic.HashSet[string] ([System.StringComparer]::OrdinalIgnoreCase)
    }

    foreach ($item in $ReadState) {
        if ($item.title) { [void]$index.Titles.Add([string]$item.title) }
        if ($item.url) { [void]$index.Urls.Add([string]$item.url) }
        if ($item.arxiv_id) { [void]$index.ArxivIds.Add([string]$item.arxiv_id) }
        if ($item.zotero_key) { [void]$index.Keys.Add([string]$item.zotero_key) }
    }

    return $index
}

function Test-IsUnreadEntry {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        $Entry,

        [Parameter(Mandatory)]
        $ReadIndex
    )

    if ($Entry.Title -and $ReadIndex.Titles.Contains($Entry.Title)) { return $false }
    if ($Entry.Url -and $ReadIndex.Urls.Contains($Entry.Url)) { return $false }
    if ($Entry.ArxivId -and $ReadIndex.ArxivIds.Contains($Entry.ArxivId)) { return $false }
    return $true
}

function Get-TopicCollectionName {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        $Entry
    )

    $text = @(
        $Entry.Title
        $Entry.Abstract
        $Entry.Keywords
    ) -join ' '

    if ($text -match '(?i)\bembodied\b|\bnavigation\b|\begocentric\b') { return 'Embodied AI' }
    if ($text -match '(?i)\bworld model\b|\bworld-based\b') { return 'World Models' }
    if ($text -match '(?i)\bvla\b|vision-language-action|\bagent\b') { return 'VLA-Agents' }
    if ($text -match '(?i)\brobot\b|\brobotics\b|\bsim2real\b') { return 'Robotics' }
    if ($text -match '(?i)\bmachine learning\b|\bdeep learning\b|\btransformer\b|\bmultimodal\b') { return 'AI-ML' }
    return 'Other'
}

function Get-NextQueuedPaper {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$QueueBibPath,

        [Parameter(Mandatory)]
        [string]$ReadStatePath
    )

    $bibText = Read-Utf8TextFile -Path $QueueBibPath
    $entries = Convert-BibTextToEntries -BibText $BibText
    $readState = @(Read-ObjectArrayFile -Path $ReadStatePath)
    $index = Get-ReadStateIndex -ReadState $readState

    $priorityEntries = New-Object System.Collections.Generic.List[object]
    $normalEntries = New-Object System.Collections.Generic.List[object]

    foreach ($entry in $entries) {
        if (-not (Test-IsUnreadEntry -Entry $entry -ReadIndex $index)) {
            continue
        }

        $hasPriorityTag = ($entry.RawBody -match '(?i)codex-priority') -or ($entry.Keywords -match '(?i)codex-priority')
        if ($hasPriorityTag) {
            $priorityEntries.Add($entry) | Out-Null
        }
        else {
            $normalEntries.Add($entry) | Out-Null
        }
    }

    $selected = $null
    $selectionReason = $null
    if ($priorityEntries.Count -gt 0) {
        $selected = $priorityEntries[0]
        $selectionReason = 'preferred unread queue paper with codex-priority tag'
    }
    elseif ($normalEntries.Count -gt 0) {
        $selected = $normalEntries[0]
        $selectionReason = 'first unread paper in Better BibTeX queue'
    }

    if (-not $selected) {
        return $null
    }

    return [PSCustomObject]@{
        citation_key       = $selected.CitationKey
        zotero_key         = if ($selected.PSObject.Properties.Name -contains 'ZoteroKey' -and $selected.ZoteroKey) { $selected.ZoteroKey } else { '' }
        title              = $selected.Title
        authors            = $selected.Authors
        year               = $selected.Year
        abstract           = $selected.Abstract
        url                = $selected.Url
        doi                = $selected.DOI
        arxiv_id           = $selected.ArxivId
        file               = $selected.File
        source             = 'zotero_queue'
        topic_collection   = Get-TopicCollectionName -Entry $selected
        venue_or_arxiv     = if ($selected.Year) { "Queue paper / $($selected.Year)" } else { 'Queue paper' }
        selection_reason   = $selectionReason
        full_text_access   = 'unknown'
        read_date          = $null
        zotero_archive_status = 'Pending'
    }
}

function Get-ArxivApiFeed {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Url
    )

    $content = Get-WebContent -Url $Url
    return [xml]$content
}

function Search-ArxivFallbackPaper {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Config
    )

    $readState = @(Read-ObjectArrayFile -Path $Config.ReadStatePath)
    $index = Get-ReadStateIndex -ReadState $readState

    $query = (($Config.ArxivCategories | ForEach-Object { 'cat:' + $_ }) -join '+OR+')
    $url = "https://export.arxiv.org/api/query?search_query=$query&sortBy=submittedDate&sortOrder=descending&max_results=40"
    $feed = Get-ArxivApiFeed -Url $url
    $entries = @($feed.feed.entry)

    foreach ($entry in $entries) {
        $title = ((Get-XmlNodeText -Node $entry.title) -replace '\s+', ' ').Trim()
        $summary = ((Get-XmlNodeText -Node $entry.summary) -replace '\s+', ' ').Trim()
        $idText = Get-XmlNodeText -Node $entry.id
        $arxivId = Get-ArxivIdFromText -Text $idText
        $pdfUrl = $null
        foreach ($link in @($entry.link)) {
            $linkTitle = Get-XmlAttributeValue -Node $link -AttributeName 'title'
            $linkType = Get-XmlAttributeValue -Node $link -AttributeName 'type'
            $linkHref = Get-XmlAttributeValue -Node $link -AttributeName 'href'
            if ($linkTitle -eq 'pdf' -or $linkType -eq 'application/pdf') {
                $pdfUrl = $linkHref
                break
            }
        }
        if (-not $pdfUrl -and $arxivId) {
            $pdfUrl = "https://arxiv.org/pdf/$arxivId.pdf"
        }

        $candidate = [PSCustomObject]@{
            Title   = $title
            Url     = [string]$idText
            ArxivId = $arxivId
        }

        if (-not (Test-IsUnreadEntry -Entry $candidate -ReadIndex $index)) {
            continue
        }

        $text = "$title $summary"
        if ($text -notmatch $Config.ArxivKeywordRegex) {
            continue
        }

        $authors = @()
        foreach ($authorNode in @($entry.author)) {
            $authors += [string](Get-XmlNodeText -Node $authorNode.name)
        }

        $topicSource = [PSCustomObject]@{
            Title    = $title
            Abstract = $summary
            Keywords = ''
        }

        return [PSCustomObject]@{
            citation_key          = $null
            zotero_key            = ''
            title                 = $title
            authors               = (($authors | ForEach-Object { $_.Trim() }) -join ' and ')
            year                  = if ($entry.published) { ([datetime]$entry.published).Year.ToString() } else { $null }
            abstract              = $summary
            url                   = [string]$idText
            doi                   = $null
            arxiv_id              = $arxivId
            file                  = $null
            source                = 'arxiv_fallback'
            topic_collection      = Get-TopicCollectionName -Entry $topicSource
            venue_or_arxiv        = 'arXiv'
            selection_reason      = 'latest unread paper from arXiv fallback search'
            pdf_url               = $pdfUrl
            full_text_access      = 'available'
            read_date             = $null
            zotero_archive_status = 'Pending'
        }
    }

    return $null
}

function Sanitize-FileName {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Name
    )

    $invalid = [System.IO.Path]::GetInvalidFileNameChars()
    $builder = New-Object System.Text.StringBuilder
    foreach ($char in $Name.ToCharArray()) {
        if ($invalid -contains $char) {
            [void]$builder.Append(' ')
        }
        else {
            [void]$builder.Append($char)
        }
    }

    return ($builder.ToString() -replace '\s+', ' ').Trim()
}

function Get-PaperNoteBaseName {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$PaperRecord
    )

    $safeTitle = Sanitize-FileName -Name $PaperRecord.title
    return '{0} - {1}' -f $PaperRecord.read_date, $safeTitle
}

function Resolve-BibPdfPath {
    [CmdletBinding()]
    param(
        [AllowNull()]
        [string]$FileField
    )

    if ([string]::IsNullOrWhiteSpace($FileField)) {
        return $null
    }

    $matches = [regex]::Matches($FileField, '(?<path>[A-Za-z]:\\[^;]+?\.pdf)')
    foreach ($match in $matches) {
        $candidate = $match.Groups['path'].Value
        if (Test-Path -LiteralPath $candidate) {
            return $candidate
        }
    }

    return $null
}

function Get-PaperAssetPaths {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$PaperRecord,

        [Parameter(Mandatory)]
        [pscustomobject]$Config
    )

    $baseName = Get-PaperNoteBaseName -PaperRecord $PaperRecord
    $assetDir = Join-Path $Config.WorkingAssetDirectory $baseName
    $imageDir = Join-Path $assetDir 'images'

    return [PSCustomObject]@{
        base_name = $baseName
        asset_dir = $assetDir
        image_dir = $imageDir
        pdf_path  = Join-Path $assetDir 'paper.pdf'
    }
}

function Get-ArxivPdfUrl {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$PaperRecord
    )

    if ($PaperRecord.PSObject.Properties.Name -contains 'pdf_url' -and $PaperRecord.pdf_url) {
        return [string]$PaperRecord.pdf_url
    }
    if ($PaperRecord.arxiv_id) {
        return "https://arxiv.org/pdf/$($PaperRecord.arxiv_id).pdf"
    }
    return $null
}

function Get-ArxivSourceUrl {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$PaperRecord
    )

    if (-not $PaperRecord.arxiv_id) {
        return $null
    }

    return "https://export.arxiv.org/e-print/$($PaperRecord.arxiv_id)"
}

function Download-FileIfMissing {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Url,

        [Parameter(Mandatory)]
        [string]$DestinationPath
    )

    if (Test-Path -LiteralPath $DestinationPath) {
        return $DestinationPath
    }

    $parent = Split-Path -Parent $DestinationPath
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
    Save-WebFile -Url $Url -DestinationPath $DestinationPath
    return $DestinationPath
}

function Get-RelativePathForNote {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$AssetBaseName,

        [Parameter(Mandatory)]
        [string]$AbsoluteImagePath
    )

    $fileName = Split-Path -Leaf $AbsoluteImagePath
    return "_assets/$AssetBaseName/images/$fileName"
}

function Get-ExtractedImageEntries {
    [CmdletBinding()]
    param(
        [Parameter()]
        $ImageDirectory,

        [Parameter()]
        $AssetBaseName
    )

    $imageDirectoryText = [string]$ImageDirectory
    $assetBaseNameText = [string]$AssetBaseName

    if ([string]::IsNullOrWhiteSpace($imageDirectoryText) -or -not (Test-Path -LiteralPath $imageDirectoryText)) {
        return @()
    }

    $files = @(Get-ChildItem -LiteralPath $imageDirectoryText -File -Recurse -ErrorAction SilentlyContinue |
        Where-Object { $_.Extension -match '^\.(png|jpg|jpeg|webp)$' } |
        Sort-Object Length -Descending |
        Select-Object -First 6)

    $images = @()
    foreach ($file in $files) {
        $images += [PSCustomObject]@{
            path          = $file.FullName
            relative_path = Get-RelativePathForNote -AssetBaseName $assetBaseNameText -AbsoluteImagePath ([string]$file.FullName)
            caption       = ''
            source        = 'arxiv_source'
        }
    }

    return @($images)
}

function Prepare-PaperAssetsForReview {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$PaperRecord,

        [Parameter(Mandatory)]
        [pscustomobject]$Config
    )

    $paths = Get-PaperAssetPaths -PaperRecord $PaperRecord -Config $Config
    New-Item -ItemType Directory -Force -Path $paths.asset_dir | Out-Null
    New-Item -ItemType Directory -Force -Path $paths.image_dir | Out-Null

    $localPdfPath = $null
    $pdfUrl = Get-ArxivPdfUrl -PaperRecord $PaperRecord
    $localBibPdf = $null
    if ($PaperRecord.PSObject.Properties.Name -contains 'file' -and $PaperRecord.file) {
        $localBibPdf = Resolve-BibPdfPath -FileField $PaperRecord.file
    }

    if ($localBibPdf) {
        Copy-Item -LiteralPath $localBibPdf -Destination $paths.pdf_path -Force
        $localPdfPath = $paths.pdf_path
        $PaperRecord.full_text_access = 'available'
    }
    elseif ($pdfUrl) {
        try {
            Download-FileIfMissing -Url $pdfUrl -DestinationPath $paths.pdf_path | Out-Null
            $localPdfPath = $paths.pdf_path
            $PaperRecord.full_text_access = 'available'
        }
        catch {
            $PaperRecord.full_text_access = 'abstract_only'
        }
    }
    else {
        $PaperRecord.full_text_access = 'abstract_only'
    }

    if ($PaperRecord.arxiv_id) {
        $sourceArchivePath = Join-Path $paths.asset_dir 'source.tar'
        $extractRoot = Join-Path $paths.asset_dir 'source'
        try {
            if (-not (Test-Path -LiteralPath $sourceArchivePath)) {
                Download-FileIfMissing -Url (Get-ArxivSourceUrl -PaperRecord $PaperRecord) -DestinationPath $sourceArchivePath | Out-Null
            }
            if (-not (Test-Path -LiteralPath $extractRoot)) {
                New-Item -ItemType Directory -Force -Path $extractRoot | Out-Null
                & tar.exe -xf $sourceArchivePath -C $extractRoot 2>$null
            }
            $candidateImages = Get-ChildItem -LiteralPath $extractRoot -File -Recurse -ErrorAction SilentlyContinue |
                Where-Object { $_.Extension -match '^\.(png|jpg|jpeg|webp)$' } |
                Sort-Object Length -Descending |
                Select-Object -First 6

            foreach ($image in $candidateImages) {
                $destination = Join-Path $paths.image_dir $image.Name
                if (-not (Test-Path -LiteralPath $destination)) {
                    Copy-Item -LiteralPath $image.FullName -Destination $destination -Force
                }
            }
        }
        catch {
            # Image extraction is best-effort; keep the paper flow moving even if it fails.
        }
    }

    $PaperRecord | Add-Member -NotePropertyName pdf_url -NotePropertyValue $pdfUrl -Force
    $PaperRecord | Add-Member -NotePropertyName local_pdf_path -NotePropertyValue $localPdfPath -Force
    $PaperRecord | Add-Member -NotePropertyName asset_directory -NotePropertyValue $paths.asset_dir -Force
    $PaperRecord | Add-Member -NotePropertyName images -NotePropertyValue (Get-ExtractedImageEntries -ImageDirectory $paths.image_dir -AssetBaseName $paths.base_name) -Force

    return $PaperRecord
}

function Copy-NoteAssetDirectory {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$SourceNotePath,

        [Parameter(Mandatory)]
        [string]$DestinationNotePath
    )

    $sourceDir = Split-Path -Parent $SourceNotePath
    $destinationDir = Split-Path -Parent $DestinationNotePath
    $noteBaseName = [System.IO.Path]::GetFileNameWithoutExtension($SourceNotePath)
    $sourceAssetDir = Join-Path (Join-Path $sourceDir '_assets') $noteBaseName
    $destinationAssetRoot = Join-Path $destinationDir '_assets'
    $destinationAssetDir = Join-Path $destinationAssetRoot $noteBaseName

    if (-not (Test-Path -LiteralPath $sourceAssetDir)) {
        return $null
    }

    New-Item -ItemType Directory -Force -Path $destinationAssetRoot | Out-Null
    if (Test-Path -LiteralPath $destinationAssetDir) {
        Remove-Item -LiteralPath $destinationAssetDir -Recurse -Force
    }
    Copy-Item -LiteralPath $sourceAssetDir -Destination $destinationAssetRoot -Recurse -Force
    return $destinationAssetDir
}

function Write-DailyPaperArtifacts {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$SourceNotePath,

        [Parameter(Mandatory)]
        [pscustomobject]$PaperRecord,

        [Parameter(Mandatory)]
        [pscustomobject]$Config
    )

    if (-not (Test-Path -LiteralPath $SourceNotePath)) {
        throw "Missing source note: $SourceNotePath"
    }

    New-Item -ItemType Directory -Force -Path $Config.DailyNoteDirectory | Out-Null
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Config.ReadStatePath) | Out-Null

    if ($PaperRecord.PSObject.Properties.Name -contains 'note_path' -and $PaperRecord.note_path) {
        $destinationNotePath = [string]$PaperRecord.note_path
    }
    else {
        $fileName = (Get-PaperNoteBaseName -PaperRecord $PaperRecord) + '.md'
        $destinationNotePath = Join-Path $Config.DailyNoteDirectory $fileName
    }

    $noteContent = Read-Utf8TextFile -Path $SourceNotePath
    Write-Utf8NoBomFile -Path $destinationNotePath -Content $noteContent
    $copiedAssetDir = Copy-NoteAssetDirectory -SourceNotePath $SourceNotePath -DestinationNotePath $destinationNotePath

    $state = @(Read-ObjectArrayFile -Path $Config.ReadStatePath)
    $updated = @()
    $replaced = $false

    if ($copiedAssetDir) {
        $PaperRecord | Add-Member -NotePropertyName copied_asset_directory -NotePropertyValue $copiedAssetDir -Force
    }

    foreach ($item in $state) {
        $samePaper = $false
        if ($PaperRecord.zotero_key -and $item.zotero_key -and $PaperRecord.zotero_key -eq $item.zotero_key) { $samePaper = $true }
        elseif ($PaperRecord.arxiv_id -and $item.arxiv_id -and $PaperRecord.arxiv_id -eq $item.arxiv_id) { $samePaper = $true }
        elseif ($item.title -and $PaperRecord.title -and $item.title -eq $PaperRecord.title) { $samePaper = $true }

        if ($samePaper) {
            $updated += $PaperRecord
            $replaced = $true
        }
        else {
            $updated += $item
        }
    }

    if (-not $replaced) {
        $updated += $PaperRecord
    }

    Write-JsonFile -Path $Config.ReadStatePath -Data @($updated)

    return $destinationNotePath
}

function Invoke-ZoteroRequest {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('GET', 'POST', 'PUT')]
        [string]$Method,

        [Parameter(Mandatory)]
        [string]$Url,

        [Parameter(Mandatory)]
        [string]$ApiKey,

        [string]$BodyFilePath
    )

    $arguments = @('-s', '-X', $Method, '-H', "Zotero-API-Key: $ApiKey", '-H', 'Content-Type: application/json')
    if ($BodyFilePath) {
        $arguments += @('--data-binary', "@$BodyFilePath")
    }
    $arguments += $Url

    $output = & curl.exe @arguments
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
        throw "curl exited with code $exitCode for $Url"
    }

    if ($output -is [System.Array]) {
        $output = $output -join "`n"
    }

    if ([string]::IsNullOrWhiteSpace($output)) {
        return $null
    }

    return $output | ConvertFrom-Json
}

function Get-ZoteroItemForPaper {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$PaperRecord,

        [Parameter(Mandatory)]
        [hashtable]$Secrets
    )

    $uid = $Secrets['ZOTERO_USER_ID']
    $apiKey = $Secrets['ZOTERO_API_KEY']
    if (-not $uid -or -not $apiKey) {
        throw 'ZOTERO_USER_ID or ZOTERO_API_KEY is missing.'
    }

    if ($PaperRecord.zotero_key) {
        return Invoke-ZoteroRequest -Method GET -Url "https://api.zotero.org/users/$uid/items/$($PaperRecord.zotero_key)" -ApiKey $apiKey
    }

    $queries = @()
    if ($PaperRecord.arxiv_id) { $queries += $PaperRecord.arxiv_id }
    if ($PaperRecord.title) { $queries += $PaperRecord.title }

    foreach ($query in $queries) {
        $encoded = [uri]::EscapeDataString($query)
        $items = ConvertTo-FlatObjectArray (Invoke-ZoteroRequest -Method GET -Url "https://api.zotero.org/users/$uid/items?q=$encoded&limit=20" -ApiKey $apiKey)
        foreach ($item in $items) {
            if ($item.data.itemType -eq 'attachment') { continue }

            $archiveId = $item.data.archiveID
            $url = $item.data.url
            $title = $item.data.title

            if ($PaperRecord.arxiv_id -and ((Get-ArxivIdFromText -Text $archiveId) -eq $PaperRecord.arxiv_id)) {
                return $item
            }
            if ($PaperRecord.arxiv_id -and ((Get-ArxivIdFromText -Text $url) -eq $PaperRecord.arxiv_id)) {
                return $item
            }
            if ($PaperRecord.title -and $title -eq $PaperRecord.title) {
                return $item
            }
        }
    }

    return $null
}

function Get-ZoteroCollectionsMap {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [hashtable]$Secrets
    )

    $uid = $Secrets['ZOTERO_USER_ID']
    $apiKey = $Secrets['ZOTERO_API_KEY']
    $collections = ConvertTo-FlatObjectArray (Invoke-ZoteroRequest -Method GET -Url "https://api.zotero.org/users/$uid/collections?limit=200" -ApiKey $apiKey)
    $map = @{}
    foreach ($collection in $collections) {
        $map[$collection.data.name] = $collection.key
    }
    return $map
}

function Add-PendingZoteroSync {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$PaperRecord,

        [Parameter(Mandatory)]
        [string]$PendingSyncPath,

        [string]$ErrorMessage
    )

    $pending = @(Read-ObjectArrayFile -Path $PendingSyncPath)
    $updated = @()
    $replaced = $false

    $pendingRecord = [PSCustomObject]@{
        title            = $PaperRecord.title
        url              = $PaperRecord.url
        arxiv_id         = $PaperRecord.arxiv_id
        zotero_key       = $PaperRecord.zotero_key
        topic_collection = $PaperRecord.topic_collection
        source           = $PaperRecord.source
        read_date        = $PaperRecord.read_date
        note_path        = $PaperRecord.note_path
        error            = $ErrorMessage
        queued_at        = (Get-Date).ToString('s')
    }

    foreach ($item in $pending) {
        $samePaper = $false
        if ($pendingRecord.zotero_key -and $item.zotero_key -and $pendingRecord.zotero_key -eq $item.zotero_key) { $samePaper = $true }
        elseif ($pendingRecord.arxiv_id -and $item.arxiv_id -and $pendingRecord.arxiv_id -eq $item.arxiv_id) { $samePaper = $true }
        elseif ($pendingRecord.title -and $item.title -and $pendingRecord.title -eq $item.title) { $samePaper = $true }

        if ($samePaper) {
            $updated += $pendingRecord
            $replaced = $true
        }
        else {
            $updated += $item
        }
    }

    if (-not $replaced) {
        $updated += $pendingRecord
    }

    Write-JsonFile -Path $PendingSyncPath -Data @($updated)
}

function Remove-PendingZoteroSync {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$PaperRecord,

        [Parameter(Mandatory)]
        [string]$PendingSyncPath
    )

    $pending = @(Read-ObjectArrayFile -Path $PendingSyncPath)
    $remaining = foreach ($item in $pending) {
        $samePaper = $false
        if ($PaperRecord.zotero_key -and $item.zotero_key -and $PaperRecord.zotero_key -eq $item.zotero_key) { $samePaper = $true }
        elseif ($PaperRecord.arxiv_id -and $item.arxiv_id -and $PaperRecord.arxiv_id -eq $item.arxiv_id) { $samePaper = $true }
        elseif ($PaperRecord.title -and $item.title -and $PaperRecord.title -eq $item.title) { $samePaper = $true }

        if (-not $samePaper) { $item }
    }

    Write-JsonFile -Path $PendingSyncPath -Data @($remaining)
}

function New-ZoteroItemForPaper {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$PaperRecord,

        [Parameter(Mandatory)]
        [pscustomobject]$Config,

        [Parameter(Mandatory)]
        [hashtable]$Secrets
    )

    $collectionsMap = Get-ZoteroCollectionsMap -Secrets $Secrets
    $targetKey = $collectionsMap[$PaperRecord.topic_collection]
    if (-not $targetKey) {
        throw "Missing target Zotero collection '$($PaperRecord.topic_collection)'."
    }

    $payloadObject = @(
        [PSCustomObject]@{
            itemType       = 'preprint'
            title          = $PaperRecord.title
            creators       = @(Convert-AuthorsToZoteroCreators -Authors $PaperRecord.authors)
            abstractNote   = if ($PaperRecord.PSObject.Properties.Name -contains 'abstract' ) { $PaperRecord.abstract } else { '' }
            repository     = 'arXiv'
            archiveID      = if ($PaperRecord.arxiv_id) { "arXiv:$($PaperRecord.arxiv_id)" } else { '' }
            url            = $PaperRecord.url
            libraryCatalog = 'arXiv.org'
            date           = if ($PaperRecord.PSObject.Properties.Name -contains 'year' -and $PaperRecord.year) { $PaperRecord.year } else { '' }
            collections    = @($targetKey)
            extra          = if ($PaperRecord.arxiv_id) { "arXiv:$($PaperRecord.arxiv_id)" } else { '' }
        }
    )

    $tempPath = Join-Path ([System.IO.Path]::GetTempPath()) ('paperpilot-zotero-create-' + [guid]::NewGuid().ToString() + '.json')
    Write-Utf8NoBomFile -Path $tempPath -Content ($payloadObject | ConvertTo-Json -Depth 20 -Compress)

    try {
        $result = Invoke-ZoteroRequest -Method POST -Url "https://api.zotero.org/users/$($Secrets['ZOTERO_USER_ID'])/items" -ApiKey $Secrets['ZOTERO_API_KEY'] -BodyFilePath $tempPath
    }
    finally {
        if (Test-Path -LiteralPath $tempPath) {
            Remove-Item -LiteralPath $tempPath -Force
        }
    }

    $item = Get-ZoteroItemForPaper -PaperRecord $PaperRecord -Secrets $Secrets
    if (-not $item) {
        throw 'Created Zotero item but failed to look it up again.'
    }

    return [PSCustomObject]@{
        zotero_key            = $item.data.key
        topic_collection_name = $PaperRecord.topic_collection
        status_text           = "Created in $($PaperRecord.topic_collection) from arXiv fallback"
    }
}

function Sync-ZoteroPaper {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$PaperRecord,

        [Parameter(Mandatory)]
        [pscustomobject]$Config
    )

    $secrets = Read-EnvFile -Path $Config.SecretsPath
    if (-not $secrets['ZOTERO_API_KEY']) {
        throw 'ZOTERO_API_KEY is missing in the local secrets file.'
    }

    if ($PaperRecord.source -eq 'zotero_queue') {
        $item = Get-ZoteroItemForPaper -PaperRecord $PaperRecord -Secrets $secrets
        if (-not $item) {
            throw "Could not find a Zotero item for '$($PaperRecord.title)'."
        }

        $collectionsMap = Get-ZoteroCollectionsMap -Secrets $secrets
        $targetKey = $collectionsMap[$PaperRecord.topic_collection]
        $queueKey = $collectionsMap[$Config.QueueCollectionName]

        if (-not $targetKey) {
            throw "Missing target Zotero collection '$($PaperRecord.topic_collection)'."
        }
        if (-not $queueKey) {
            throw "Missing queue Zotero collection '$($Config.QueueCollectionName)'."
        }

        $itemData = $item.data
        $existingCollections = @($itemData.collections | Where-Object { $_ -and $_ -ne $queueKey })
        if ($existingCollections -notcontains $targetKey) {
            $existingCollections += $targetKey
        }
        $itemData.collections = @($existingCollections)
        $paperKey = $itemData.key

        $tempPath = Join-Path ([System.IO.Path]::GetTempPath()) "paperpilot-zotero-$paperKey.json"
        $payload = $itemData | ConvertTo-Json -Depth 20 -Compress
        Write-Utf8NoBomFile -Path $tempPath -Content $payload

        try {
            Invoke-ZoteroRequest -Method PUT -Url "https://api.zotero.org/users/$($secrets['ZOTERO_USER_ID'])/items/$paperKey" -ApiKey $secrets['ZOTERO_API_KEY'] -BodyFilePath $tempPath | Out-Null
        }
        finally {
            if (Test-Path -LiteralPath $tempPath) {
                Remove-Item -LiteralPath $tempPath -Force
            }
        }

        return [PSCustomObject]@{
            zotero_key            = $paperKey
            topic_collection_name = $PaperRecord.topic_collection
            status_text           = "Archived to $($PaperRecord.topic_collection); removed from $($Config.QueueCollectionName)"
        }
    }

    $existingItem = Get-ZoteroItemForPaper -PaperRecord $PaperRecord -Secrets $secrets
    if ($existingItem) {
        $paperKey = $existingItem.data.key
        $collectionsMap = Get-ZoteroCollectionsMap -Secrets $secrets
        $targetKey = $collectionsMap[$PaperRecord.topic_collection]
        if (-not $targetKey) {
            throw "Missing target Zotero collection '$($PaperRecord.topic_collection)'."
        }

        $itemData = $existingItem.data
        $existingCollections = @($itemData.collections)
        if ($existingCollections -notcontains $targetKey) {
            $existingCollections += $targetKey
            $itemData.collections = @($existingCollections)

            $tempPath = Join-Path ([System.IO.Path]::GetTempPath()) "paperpilot-zotero-$paperKey.json"
            Write-Utf8NoBomFile -Path $tempPath -Content ($itemData | ConvertTo-Json -Depth 20 -Compress)
            try {
                Invoke-ZoteroRequest -Method PUT -Url "https://api.zotero.org/users/$($secrets['ZOTERO_USER_ID'])/items/$paperKey" -ApiKey $secrets['ZOTERO_API_KEY'] -BodyFilePath $tempPath | Out-Null
            }
            finally {
                if (Test-Path -LiteralPath $tempPath) {
                    Remove-Item -LiteralPath $tempPath -Force
                }
            }
        }

        return [PSCustomObject]@{
            zotero_key            = $paperKey
            topic_collection_name = $PaperRecord.topic_collection
            status_text           = "Added to $($PaperRecord.topic_collection) from arXiv fallback"
        }
    }

    return New-ZoteroItemForPaper -PaperRecord $PaperRecord -Config $Config -Secrets $secrets
}

function Update-NoteArchiveStatus {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$NotePath,

        [Parameter(Mandatory)]
        [string]$StatusText,

        [string]$ZoteroKey,

        [string]$ArxivId
    )

    $content = Read-Utf8TextFile -Path $NotePath
    $content = [regex]::Replace($content, '(?m)^- Zotero Archive Status:.*$', "- Zotero Archive Status: $StatusText")

    if ($ZoteroKey) {
        $replacement = "- Zotero Key / arXiv ID: $ZoteroKey"
        if ($ArxivId) {
            $replacement += " / arXiv:$ArxivId"
        }
        $content = [regex]::Replace($content, '(?m)^- Zotero Key / arXiv ID:.*$', $replacement)
    }

    Write-Utf8NoBomFile -Path $NotePath -Content $content
}

function Invoke-PendingZoteroSyncRetry {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [pscustomobject]$Config
    )

    $pending = @(Read-ObjectArrayFile -Path $Config.PendingSyncPath)
    $results = New-Object System.Collections.Generic.List[object]

    foreach ($item in $pending) {
        $record = [PSCustomObject]@{
            title                 = $item.title
            url                   = $item.url
            arxiv_id              = $item.arxiv_id
            zotero_key            = $item.zotero_key
            topic_collection      = $item.topic_collection
            source                = $item.source
            read_date             = $item.read_date
            note_path             = $item.note_path
            zotero_archive_status = 'PendingSync'
            zotero_archive_error  = $item.error
        }

        try {
            $archiveResult = Sync-ZoteroPaper -PaperRecord $record -Config $Config
            $record.zotero_key = $archiveResult.zotero_key
            $record.zotero_archive_status = 'Archived'
            $record.zotero_archive_error = $null
            if ($record.note_path -and (Test-Path -LiteralPath $record.note_path)) {
                Update-NoteArchiveStatus -NotePath $record.note_path -StatusText $archiveResult.status_text -ZoteroKey $record.zotero_key -ArxivId $record.arxiv_id
            }
            Remove-PendingZoteroSync -PaperRecord $record -PendingSyncPath $Config.PendingSyncPath
            $results.Add([PSCustomObject]@{
                title  = $record.title
                status = 'Archived'
                key    = $record.zotero_key
            }) | Out-Null
        }
        catch {
            Add-PendingZoteroSync -PaperRecord $record -PendingSyncPath $Config.PendingSyncPath -ErrorMessage $_.Exception.Message
            $results.Add([PSCustomObject]@{
                title  = $record.title
                status = 'PendingSync'
                error  = $_.Exception.Message
            }) | Out-Null
        }
    }

    return @($results.ToArray())
}

Export-ModuleMember -Function *
