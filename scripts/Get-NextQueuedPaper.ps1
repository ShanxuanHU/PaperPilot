[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot 'DailyPaperAutomation.psm1') -Force -DisableNameChecking

$config = Get-DefaultAutomationConfig
$paper = Get-NextQueuedPaper -QueueBibPath $config.QueueBibPath -ReadStatePath $config.ReadStatePath

if ($null -eq $paper) {
    Write-Output '{}'
    exit 0
}

$paper | ConvertTo-Json -Depth 10
