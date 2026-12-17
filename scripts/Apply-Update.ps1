# Easy2USB 更新套用器：等主程式關閉 → 備份 → 覆蓋 → 重新開啟
param([string]$Source, [string]$Target, [int]$ParentPid, [string]$Relaunch)

Add-Type -AssemblyName System.Windows.Forms

try { Wait-Process -Id $ParentPid -Timeout 30 -ErrorAction SilentlyContinue } catch {}
Start-Sleep -Milliseconds 800

$backup = Join-Path $env:TEMP ('Easy2USB-backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
& robocopy.exe $Target $backup /E /R:2 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null

& robocopy.exe $Source $Target /E /R:3 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) {
    & robocopy.exe $backup $Target /E /R:3 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
    [void][System.Windows.Forms.MessageBox]::Show("更新失敗，已還原成原本的版本。`r`n備份在：$backup", 'Easy2USB', 'OK', 'Error')
} else {
    Remove-Item $backup -Recurse -Force -ErrorAction SilentlyContinue
}

$bat = Join-Path $Target $Relaunch
if (Test-Path $bat) { Start-Process -FilePath $bat -WorkingDirectory $Target }
