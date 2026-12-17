# 登入時自動連接記住的裝置（由排程工作在背景執行）
. "$PSScriptRoot\Common.ps1"
$cfg = Load-ClientCfg
if (-not $cfg.Server -or -not $cfg.Devices.Count) { exit 0 }
$exe = Get-UsbipExe
if (-not $exe) { exit 1 }

# 最多重試 2 分鐘（等網路和伺服器準備好）
for ($i = 0; $i -lt 24; $i++) {
    if (Test-Port $cfg.Server) {
        $have = @(Get-Attached | ForEach-Object { $_.BusId })
        $todo = @($cfg.Devices | Where-Object { $have -notcontains $_ })
        if (-not $todo.Count) { exit 0 }
        foreach ($b in $todo) { & $exe attach -r $cfg.Server -b $b *> $null }
    }
    Start-Sleep -Seconds 5
}
