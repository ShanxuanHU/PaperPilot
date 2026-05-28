[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$InputJsonPath,

    [string]$GeneratedNotePath,

    [switch]$FinalizeToVault,

    [switch]$SkipZoteroSync
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot 'DailyPaperAutomation.psm1') -Force -DisableNameChecking

$config = Get-DefaultAutomationConfig
$retryResults = @(Invoke-PendingZoteroSyncRetry -Config $config)
$inputObject = Read-Utf8TextFile -Path $InputJsonPath | ConvertFrom-Json
$record = Convert-DailyPaperInputToRecord -InputObject $inputObject

if (-not $GeneratedNotePath) {
    $safeTitle = Sanitize-FileName -Name $record.title
    $fileName = '{0} - {1}.md' -f $record.read_date, $safeTitle
    $GeneratedNotePath = Join-Path $config.WorkingStateDirectory $fileName
}

$noteResult = powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'New-DailyPaperNote.ps1') -InputJsonPath $InputJsonPath -OutputPath $GeneratedNotePath
$finalizeObject = $null
if ($FinalizeToVault) {
    $tempRecordPath = Join-Path ([System.IO.Path]::GetTempPath()) ('paperpilot-record-' + [guid]::NewGuid().ToString() + '.json')
    Write-JsonFile -Path $tempRecordPath -Data $record
    try {
        $finalizeArgs = @(
            '-NoProfile'
            '-ExecutionPolicy'
            'Bypass'
            '-File'
            (Join-Path $PSScriptRoot 'Finalize-DailyPaper.ps1')
            '-SourceNotePath'
            $GeneratedNotePath
            '-PaperRecordPath'
            $tempRecordPath
        )
        if ($SkipZoteroSync) {
            $finalizeArgs += '-SkipZoteroSync'
        }

        $finalizeResult = powershell @finalizeArgs
        $finalizeObject = $finalizeResult | ConvertFrom-Json
    }
    finally {
        if (Test-Path -LiteralPath $tempRecordPath) {
            Remove-Item -LiteralPath $tempRecordPath -Force
        }
    }
}

[PSCustomObject]@{
    pending_sync_retry = $retryResults
    note = ($noteResult | ConvertFrom-Json)
    finalize = $finalizeObject
} | ConvertTo-Json -Depth 10
