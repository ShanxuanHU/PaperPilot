[CmdletBinding()]
param(
    [string]$OutputPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot 'DeepReadAutomation.psm1') -Force -DisableNameChecking

$config = Get-DeepReadAutomationConfig
$retryResults = @(Invoke-PendingZoteroSyncRetry -Config $config)
$paper = Get-NextQueuedPaper -QueueBibPath $config.QueueBibPath -ReadStatePath $config.ReadStatePath

if ($null -eq $paper) {
    [PSCustomObject]@{
        status = 'empty_queue'
        pending_sync_retry = $retryResults
    } | ConvertTo-Json -Depth 5
    exit 0
}

if (-not ($paper.PSObject.Properties.Name -contains 'read_date') -or -not $paper.read_date) {
    $paper | Add-Member -NotePropertyName read_date -NotePropertyValue (Get-Date -Format 'yyyy-MM-dd') -Force
}
if (-not ($paper.PSObject.Properties.Name -contains 'zotero_archive_status') -or -not $paper.zotero_archive_status) {
    $paper | Add-Member -NotePropertyName zotero_archive_status -NotePropertyValue 'Pending' -Force
}

$paper = Prepare-PaperAssetsForReview -PaperRecord $paper -Config $config
$template = Get-DeepReadInputTemplate -PaperRecord $paper
if (-not $OutputPath) {
    $safeTitle = Sanitize-FileName -Name $paper.title
    $fileName = '{0} - {1}.deep-read.json' -f $paper.read_date, $safeTitle
    $OutputPath = Join-Path $config.WorkingStateDirectory $fileName
}

Write-JsonFile -Path $OutputPath -Data $template

[PSCustomObject]@{
    status = 'ready_for_summary'
    input_template_path = $OutputPath
    pending_sync_retry = $retryResults
    paper = $paper
} | ConvertTo-Json -Depth 10
