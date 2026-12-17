# Easy2USB server setup (usbipd-win), called by Server-GUI.ps1
param([switch]$AllowHyperV, [switch]$SetPrivate)
. "$PSScriptRoot\Common.ps1"
$Host.UI.RawUI.WindowTitle = T 'is.title'

function Fail([string]$m) { Write-Err $m; Wait-Key; exit 1 }

if (-not (Test-IsAdmin)) { Fail (T 'common.needAdmin') }
if (-not [Environment]::Is64BitOperatingSystem) { Fail (T 'inst.only64') }

Write-Step (T 'is.step1')
$exe = Get-UsbipdExe
if ($exe) {
    Write-Ok (T 'inst.already' $exe)
} else {
    Install-ViaWinget 'dorssel.usbipd-win'
    $exe = Get-UsbipdExe
    if (-not $exe) {
        Write-Warn2 (T 'inst.wingetFail')
        try {
            $arch = Get-Arch
            $msi = Get-GitHubAsset 'dorssel/usbipd-win' @("(?i)$arch\.msi$", '(?i)\.msi$')
            $p = Start-Process msiexec.exe -ArgumentList "/i `"$msi`" /qn /norestart" -Wait -PassThru
            if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 3010) { throw (T 'inst.exitCode' $p.ExitCode) }
        } catch { Write-Err (T 'inst.dlFail' $_.Exception.Message) }
        $exe = Get-UsbipdExe
    }
    if (-not $exe) { Fail (T 'is.manual') }
    Write-Ok (T 'inst.done' $exe)
}

Write-Step (T 'is.step2')
try {
    Set-Service -Name usbipd -StartupType Automatic -ErrorAction Stop
    Start-Service -Name usbipd -ErrorAction Stop
    Write-Ok (T 'is.svcOk')
} catch { Write-Warn2 (T 'is.svcFail' $_.Exception.Message) }

Write-Step (T 'is.step3')
if (-not (Get-NetFirewallRule -DisplayName $FwRuleName -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -DisplayName $FwRuleName -Direction Inbound -Protocol TCP -LocalPort 3240 `
        -Action Allow -Profile Domain,Private -RemoteAddress LocalSubnet | Out-Null
}
Write-Ok (T 'is.fwOk')
if ($SetPrivate) {
    Get-NetConnectionProfile | Where-Object { $_.NetworkCategory -eq 'Public' } | Set-NetConnectionProfile -NetworkCategory Private
    Write-Ok (T 'is.private')
}
if ($AllowHyperV) { Enable-HyperVFirewall }

Write-Host ""
Write-Ok (T 'is.finished')
Start-Sleep -Seconds 3
exit 0
