[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$SourceNotePath,

    [Parameter(Mandatory)]
    [string]$BriefJsonPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot 'MorningBriefAutomation.psm1') -Force -DisableNameChecking

$config = Get-MorningBriefAutomationConfig
$inputObject = Read-Utf8TextFile -Path $BriefJsonPath | ConvertFrom-Json
$markdown = Read-Utf8TextFile -Path $SourceNotePath
$noteErrors = @(Test-MorningBriefMarkdown -Markdown $markdown)
if ($noteErrors.Count -gt 0) {
    throw ('Source morning brief failed validation: ' + ($noteErrors -join '; '))
}

$destinationNotePath = [string]$inputObject.brief.note_path
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $destinationNotePath) | Out-Null
Write-Utf8NoBomFile -Path $destinationNotePath -Content $markdown

[PSCustomObject]@{
    note_path = $destinationNotePath
    paper_count = @($inputObject.papers).Count
} | ConvertTo-Json -Depth 10
