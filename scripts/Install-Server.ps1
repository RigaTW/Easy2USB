# USB/IP 伺服器端安裝 (usbipd-win)，由 Server-GUI.ps1 呼叫
param([switch]$AllowHyperV, [switch]$SetPrivate)
. "$PSScriptRoot\Common.ps1"
$Host.UI.RawUI.WindowTitle = 'USB/IP 伺服器端 - 安裝中'

function Fail([string]$m) { Write-Err $m; Wait-Key; exit 1 }

if (-not (Test-IsAdmin)) { Fail "請用系統管理員身分執行" }
if (-not [Environment]::Is64BitOperatingSystem) { Fail "只支援 64 位元 Windows" }

Write-Step "1/3 安裝 usbipd-win"
$exe = Get-UsbipdExe
if ($exe) {
    Write-Ok "已經安裝：$exe"
} else {
    Install-ViaWinget 'dorssel.usbipd-win'
    $exe = Get-UsbipdExe
    if (-not $exe) {
        Write-Warn2 "winget 安裝沒有成功，改從 GitHub 下載 ..."
        try {
            $arch = Get-Arch
            $msi = Get-GitHubAsset 'dorssel/usbipd-win' @("(?i)$arch\.msi$", '(?i)\.msi$')
            $p = Start-Process msiexec.exe -ArgumentList "/i `"$msi`" /qn /norestart" -Wait -PassThru
            if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 3010) { throw "MSI 結束代碼 $($p.ExitCode)" }
        } catch { Write-Err "下載或安裝失敗：$($_.Exception.Message)" }
        $exe = Get-UsbipdExe
    }
    if (-not $exe) { Fail "安裝失敗。請到 https://github.com/dorssel/usbipd-win/releases 手動下載 .msi 安裝。" }
    Write-Ok "安裝完成：$exe"
}

Write-Step "2/3 啟動 usbipd 服務（開機自動啟動）"
try {
    Set-Service -Name usbipd -StartupType Automatic -ErrorAction Stop
    Start-Service -Name usbipd -ErrorAction Stop
    Write-Ok "服務執行中"
} catch { Write-Warn2 "服務啟動失敗：$($_.Exception.Message)（重開機後通常就會正常）" }

Write-Step "3/3 設定防火牆"
if (-not (Get-NetFirewallRule -DisplayName $FwRuleName -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -DisplayName $FwRuleName -Direction Inbound -Protocol TCP -LocalPort 3240 `
        -Action Allow -Profile Domain,Private -RemoteAddress LocalSubnet | Out-Null
}
Write-Ok "區網連入規則已就緒（只允許同網段）"
if ($SetPrivate) {
    Get-NetConnectionProfile | Where-Object { $_.NetworkCategory -eq 'Public' } | Set-NetConnectionProfile -NetworkCategory Private
    Write-Ok "已把公用網路改成私人網路"
}
if ($AllowHyperV) { Enable-HyperVFirewall }

Write-Host ""
Write-Ok "伺服器端安裝完成，這個視窗會自動關閉。"
Start-Sleep -Seconds 3
exit 0
