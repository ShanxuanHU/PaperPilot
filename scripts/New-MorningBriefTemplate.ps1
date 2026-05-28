[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$PapersJsonPath,

    [string]$OutputPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot 'MorningBriefAutomation.psm1') -Force -DisableNameChecking

$config = Get-MorningBriefAutomationConfig
$rawObject = Read-Utf8TextFile -Path $PapersJsonPath | ConvertFrom-Json
$papers = @()
if ($rawObject -is [System.Array]) {
    $papers = @($rawObject)
}
elseif ($rawObject.PSObject.Properties.Name -contains 'papers') {
    $papers = @($rawObject.papers)
}
else {
    $papers = @($rawObject)
}
if ($papers.Count -eq 0) {
    throw 'PapersJsonPath resolved to an empty paper list.'
}

$template = Get-MorningBriefInputTemplate -Papers $papers -Config $config
if (-not $OutputPath) {
    $fileName = '{0}.morning-brief.json' -f $template.brief.date
    $OutputPath = Join-Path $config.WorkingStateDirectory $fileName
}

Write-JsonFile -Path $OutputPath -Data $template

[PSCustomObject]@{
    status = 'ready_for_summary'
    input_template_path = $OutputPath
    brief = $template.brief
    paper_count = @($template.papers).Count
} | ConvertTo-Json -Depth 10
