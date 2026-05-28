[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$SourceNotePath,

    [Parameter()]
    [string]$PaperRecordJson,

    [Parameter()]
    [string]$PaperRecordPath,

    [switch]$SkipZoteroSync
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

Import-Module (Join-Path $PSScriptRoot 'DeepReadAutomation.psm1') -Force -DisableNameChecking

$config = Get-DeepReadAutomationConfig
if ($PaperRecordPath) {
    $paperRecord = Read-Utf8TextFile -Path $PaperRecordPath | ConvertFrom-Json
}
elseif ($PaperRecordJson) {
    $paperRecord = $PaperRecordJson | ConvertFrom-Json
}
else {
    throw 'Provide either -PaperRecordJson or -PaperRecordPath.'
}

$markdown = Read-Utf8TextFile -Path $SourceNotePath
$noteErrors = @(Test-DeepReadMarkdown -Markdown $markdown)
if ($noteErrors.Count -gt 0) {
    throw ('Source deep read note failed validation: ' + ($noteErrors -join '; '))
}

if ($paperRecord.PSObject.Properties.Name -notcontains 'read_date' -or -not $paperRecord.read_date) {
    $paperRecord | Add-Member -NotePropertyName read_date -NotePropertyValue (Get-Date -Format 'yyyy-MM-dd') -Force
}
if ($paperRecord.PSObject.Properties.Name -notcontains 'source' -or -not $paperRecord.source) {
    $paperRecord | Add-Member -NotePropertyName source -NotePropertyValue 'zotero_queue' -Force
}
if ($paperRecord.PSObject.Properties.Name -notcontains 'zotero_archive_status' -or -not $paperRecord.zotero_archive_status) {
    $paperRecord | Add-Member -NotePropertyName zotero_archive_status -NotePropertyValue 'Pending' -Force
}
if ($paperRecord.PSObject.Properties.Name -notcontains 'zotero_archive_error') {
    $paperRecord | Add-Member -NotePropertyName zotero_archive_error -NotePropertyValue $null -Force
}
if ($paperRecord.PSObject.Properties.Name -notcontains 'note_path' -or -not $paperRecord.note_path) {
    $fileName = (Get-PaperNoteBaseName -PaperRecord $paperRecord) + '.md'
    $paperRecord | Add-Member -NotePropertyName note_path -NotePropertyValue (Join-Path $config.DeepReadNoteDirectory $fileName) -Force
}

$destinationNotePath = Write-DailyPaperArtifacts -SourceNotePath $SourceNotePath -PaperRecord $paperRecord -Config $config
$paperRecord.note_path = $destinationNotePath

$archiveResult = $null
if (-not $SkipZoteroSync -and $paperRecord.source -eq 'zotero_queue') {
    try {
        $archiveResult = Sync-ZoteroPaper -PaperRecord $paperRecord -Config $config
        $paperRecord.zotero_key = $archiveResult.zotero_key
        $paperRecord.zotero_archive_status = 'Archived'
        $paperRecord.zotero_archive_error = $null
        Update-NoteArchiveStatus -NotePath $destinationNotePath -StatusText $archiveResult.status_text -ZoteroKey $archiveResult.zotero_key -ArxivId $paperRecord.arxiv_id
        Remove-PendingZoteroSync -PaperRecord $paperRecord -PendingSyncPath $config.PendingSyncPath
    }
    catch {
        $paperRecord.zotero_archive_status = 'PendingSync'
        $paperRecord.zotero_archive_error = $_.Exception.Message
        Update-NoteArchiveStatus -NotePath $destinationNotePath -StatusText "Pending sync: $($paperRecord.zotero_archive_error)" -ZoteroKey $paperRecord.zotero_key -ArxivId $paperRecord.arxiv_id
        Add-PendingZoteroSync -PaperRecord $paperRecord -PendingSyncPath $config.PendingSyncPath -ErrorMessage $_.Exception.Message
    }

    Write-DailyPaperArtifacts -SourceNotePath $destinationNotePath -PaperRecord $paperRecord -Config $config | Out-Null
}

[PSCustomObject]@{
    note_path              = $destinationNotePath
    read_state_path        = $config.ReadStatePath
    pending_sync_path      = $config.PendingSyncPath
    zotero_archive_status  = $paperRecord.zotero_archive_status
    zotero_archive_error   = $paperRecord.zotero_archive_error
    zotero_key             = $paperRecord.zotero_key
    topic_collection       = $paperRecord.topic_collection
} | ConvertTo-Json -Depth 10
