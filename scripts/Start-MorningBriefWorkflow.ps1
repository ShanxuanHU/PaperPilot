[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

[PSCustomObject]@{
    status = 'deprecated'
    message = 'Morning brief discovery is now skill-driven. Use skills/paperpilot-morning-brief/SKILL.md and scripts/New-MorningBriefTemplate.ps1 instead.'
} | ConvertTo-Json -Depth 5
