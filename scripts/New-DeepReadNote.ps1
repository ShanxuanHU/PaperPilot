[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$InputJsonPath,

    [string]$OutputPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot 'DeepReadAutomation.psm1') -Force -DisableNameChecking

$inputObject = Read-Utf8TextFile -Path $InputJsonPath | ConvertFrom-Json
$markdown = New-DeepReadMarkdown -InputObject $inputObject
$errors = @(Test-DeepReadMarkdown -Markdown $markdown)
if ($errors.Count -gt 0) {
    throw ('Generated deep read note failed validation: ' + ($errors -join '; '))
}

if (-not $OutputPath) {
    $config = Get-DeepReadAutomationConfig
    $safeTitle = Sanitize-FileName -Name $inputObject.paper.title
    $fileName = '{0} - {1}.md' -f $inputObject.paper.read_date, $safeTitle
    $OutputPath = Join-Path $config.WorkingStateDirectory $fileName
}

Write-Utf8NoBomFile -Path $OutputPath -Content $markdown

[PSCustomObject]@{
    output_path = $OutputPath
    validation_status = 'Passed'
} | ConvertTo-Json -Depth 5
