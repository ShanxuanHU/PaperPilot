[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot 'DailyPaperAutomation.psm1') -Force -DisableNameChecking

$config = Get-DefaultAutomationConfig
$results = Invoke-PendingZoteroSyncRetry -Config $config
$results | ConvertTo-Json -Depth 10
