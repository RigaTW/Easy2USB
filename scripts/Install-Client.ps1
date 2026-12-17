# USB/IP 使用者端安裝 (usbip-win2)，由 Client-GUI.ps1 呼叫
. "$PSScriptRoot\Common.ps1"
$Host.UI.RawUI.WindowTitle = 'USB/IP 使用者端 - 安裝中'

function Fail([string]$m) { Write-Err $m; Wait-Key; exit 1 }

if (-not (Test-IsAdmin)) { Fail "請用系統管理員身分執行" }

Write-Step "1/2 檢查系統"
$build = [Environment]::OSVersion.Version.Build
if (-not [Environment]::Is64BitOperatingSystem) { Fail "只支援 64 位元 Windows" }
if ($build -lt 18362) { Fail "需要 Windows 10 1903（組建 18362）以上，目前是 $build" }
$arch = Get-Arch
Write-Ok "Windows 組建 $build，架構 $arch"

Write-Step "2/2 安裝 usbip-win2（會安裝虛擬 USB 驅動）"
$exe = Get-UsbipExe
if ($exe) {
    Write-Ok "已經安裝：$exe"
} else {
    Install-ViaWinget 'vadimgrn.usbip-win2'
    $exe = Get-UsbipExe
    if (-not $exe) {
        Write-Warn2 "winget 安裝沒有成功，改從 GitHub 下載 ..."
        try {
            $setup = Get-GitHubAsset 'vadimgrn/usbip-win2' @("(?i)$arch.*\.exe$") -AllowPrerelease
            $p = Start-Process $setup -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-' -Wait -PassThru
            if ($p.ExitCode -ne 0) { Write-Warn2 "安裝程式結束代碼 $($p.ExitCode)" }
        } catch { Write-Err "下載或安裝失敗：$($_.Exception.Message)" }
        $exe = Get-UsbipExe
    }
    if (-not $exe) { Fail "安裝失敗。請到 https://github.com/vadimgrn/usbip-win2/releases 手動下載安裝。" }
    Write-Ok "安裝完成：$exe"
}

Write-Host ""
Write-Ok "使用者端安裝完成，這個視窗會自動關閉。"
Start-Sleep -Seconds 3
exit 0
