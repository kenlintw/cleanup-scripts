$backupPath = "C:\文中資料備份"
$daysToKeep = 5

$cutoffDate = (Get-Date).AddDays(-$daysToKeep)

Get-ChildItem -Path $backupPath -Directory -Force | Where-Object {
    $_.LastWriteTime -lt $cutoffDate
} | ForEach-Object {
    Write-Host "Deleting: $($_.FullName)"
    Remove-Item -Path $_.FullName -Recurse -Force
    Write-Host "Deleted: $($_.Name)"
}

Write-Host "Cleanup completed."
