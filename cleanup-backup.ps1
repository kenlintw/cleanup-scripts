<#
.SYNOPSIS
    Cleans up old backup directories (and optionally files) from a specified path.

.DESCRIPTION
    Removes subdirectories (and optionally files) older than a specified number of days
    from the target backup path. Supports dry-run mode, file logging, and summary reporting.

.PARAMETER BackupPath
    The path to the backup directory to clean up. Defaults to "C:\文中資料備份".

.PARAMETER DaysToKeep
    Number of days to retain. Items older than this will be deleted. Defaults to 5.

.PARAMETER IncludeFiles
    If specified, also deletes old files (not just directories) in the backup path.

.PARAMETER DryRun
    If specified, only previews what would be deleted without actually removing anything.

.PARAMETER LogPath
    Path to a log file. If specified, all output is also written to this file.

.EXAMPLE
    .\cleanup-backup.ps1
    Cleans up directories older than 5 days from the default backup path.

.EXAMPLE
    .\cleanup-backup.ps1 -BackupPath "D:\Backups" -DaysToKeep 30
    Cleans up directories older than 30 days from D:\Backups.

.EXAMPLE
    .\cleanup-backup.ps1 -DryRun
    Previews what would be deleted without making any changes.

.EXAMPLE
    .\cleanup-backup.ps1 -IncludeFiles -LogPath "C:\Logs\cleanup.log"
    Cleans up directories and files, logging output to the specified file.
#>

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$BackupPath = "C:\文中資料備份",

    [Parameter(Position = 1)]
    [int]$DaysToKeep = 5,

    [switch]$IncludeFiles,

    [switch]$DryRun,

    [string]$LogPath
)

# --- Helper: write to console and optionally to log file ---
function Write-Log {
    param(
        [string]$Message,
        [ValidateSet("Info", "Warning", "Error")]
        [string]$Level = "Info"
    )

    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $formatted = "[$timestamp] [$Level] $Message"

    switch ($Level) {
        "Info"    { Write-Host $formatted }
        "Warning" { Write-Host $formatted -ForegroundColor Yellow }
        "Error"   { Write-Host $formatted -ForegroundColor Red }
    }

    if ($LogPath) {
        $formatted | Out-File -FilePath $LogPath -Append -Encoding UTF8
    }
}

# --- Validate backup path ---
if (-not (Test-Path -Path $BackupPath -PathType Container)) {
    Write-Log "Backup path does not exist: $BackupPath" -Level Error
    exit 1
}

# --- Setup ---
$cutoffDate = (Get-Date).AddDays(-$DaysToKeep)
$deletedCount = 0
$errorCount = 0
$freedBytes = 0

$modeLabel = if ($DryRun) { "DRY RUN" } else { "LIVE" }
Write-Log "=== Cleanup started ($modeLabel) ==="
Write-Log "Backup path : $BackupPath"
Write-Log "Retention    : $DaysToKeep days (cutoff: $cutoffDate)"
Write-Log "Include files: $IncludeFiles"
Write-Log ""

# --- Collect items to delete ---
$itemsToDelete = @()

# Directories
$oldDirs = Get-ChildItem -Path $BackupPath -Directory -Force | Where-Object {
    $_.LastWriteTime -lt $cutoffDate
}
if ($oldDirs) {
    $itemsToDelete += $oldDirs
}

# Files (if requested)
if ($IncludeFiles) {
    $oldFiles = Get-ChildItem -Path $BackupPath -File -Force | Where-Object {
        $_.LastWriteTime -lt $cutoffDate
    }
    if ($oldFiles) {
        $itemsToDelete += $oldFiles
    }
}

if ($itemsToDelete.Count -eq 0) {
    Write-Log "No items older than $DaysToKeep days found. Nothing to clean up."
} else {
    Write-Log "Found $($itemsToDelete.Count) item(s) to delete."
    Write-Log ""
}

# --- Process deletions ---
foreach ($item in $itemsToDelete) {
    $itemSize = 0
    try {
        # Calculate size
        if ($item.PSIsContainer) {
            $itemSize = (Get-ChildItem -Path $item.FullName -Recurse -Force -File -ErrorAction SilentlyContinue |
                Measure-Object -Property Length -Sum).Sum
            if (-not $itemSize) { $itemSize = 0 }
        } else {
            $itemSize = $item.Length
        }

        $sizeLabel = "{0:N2} MB" -f ($itemSize / 1MB)

        if ($DryRun) {
            Write-Log "[DRY RUN] Would delete: $($item.FullName) ($sizeLabel, Last modified: $($item.LastWriteTime))"
        } else {
            Write-Log "Deleting: $($item.FullName) ($sizeLabel)"
            Remove-Item -Path $item.FullName -Recurse -Force -ErrorAction Stop
            Write-Log "Deleted: $($item.Name)"
        }

        $deletedCount++
        $freedBytes += $itemSize
    }
    catch {
        $errorCount++
        Write-Log "Failed to delete: $($item.FullName) - $($_.Exception.Message)" -Level Error
    }
}

# --- Summary ---
Write-Log ""
Write-Log "=== Cleanup Summary ==="
$freedLabel = "{0:N2} MB" -f ($freedBytes / 1MB)
if ($DryRun) {
    Write-Log "Items that would be deleted: $deletedCount"
    Write-Log "Space that would be freed  : $freedLabel"
} else {
    Write-Log "Items deleted : $deletedCount"
    Write-Log "Space freed   : $freedLabel"
}
if ($errorCount -gt 0) {
    Write-Log "Errors        : $errorCount" -Level Warning
}
Write-Log "=== Cleanup completed ==="
