[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$InputJsonPath,

    [string]$OutputPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot 'MorningBriefAutomation.psm1') -Force -DisableNameChecking

$inputObject = Read-Utf8TextFile -Path $InputJsonPath | ConvertFrom-Json
$markdown = New-MorningBriefMarkdown -InputObject $inputObject
$errors = @(Test-MorningBriefMarkdown -Markdown $markdown)
if ($errors.Count -gt 0) {
    throw ('Generated morning brief failed validation: ' + ($errors -join '; '))
}

if (-not $OutputPath) {
    $config = Get-MorningBriefAutomationConfig
    $fileName = '{0} - morning-brief.md' -f $inputObject.brief.date
    $OutputPath = Join-Path $config.WorkingStateDirectory $fileName
}

Write-Utf8NoBomFile -Path $OutputPath -Content $markdown

[PSCustomObject]@{
    output_path = $OutputPath
    validation_status = 'Passed'
} | ConvertTo-Json -Depth 5
