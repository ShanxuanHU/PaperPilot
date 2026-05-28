[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$InputJsonPath,

    [string]$GeneratedNotePath,

    [switch]$FinalizeToVault
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot 'MorningBriefAutomation.psm1') -Force -DisableNameChecking

$config = Get-MorningBriefAutomationConfig
$inputObject = Read-Utf8TextFile -Path $InputJsonPath | ConvertFrom-Json

if (-not $GeneratedNotePath) {
    $fileName = '{0} - morning-brief.md' -f $inputObject.brief.date
    $GeneratedNotePath = Join-Path $config.WorkingStateDirectory $fileName
}

$noteResult = powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'New-MorningBriefNote.ps1') -InputJsonPath $InputJsonPath -OutputPath $GeneratedNotePath
$finalizeObject = $null
if ($FinalizeToVault) {
    $finalizeResult = powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'Finalize-MorningBrief.ps1') -SourceNotePath $GeneratedNotePath -BriefJsonPath $InputJsonPath
    $finalizeObject = $finalizeResult | ConvertFrom-Json
}

[PSCustomObject]@{
    note = ($noteResult | ConvertFrom-Json)
    finalize = $finalizeObject
} | ConvertTo-Json -Depth 10
