# Easy2USB client setup (usbip-win2), called by Client-GUI.ps1
. "$PSScriptRoot\Common.ps1"
$Host.UI.RawUI.WindowTitle = T 'ic.title'

function Fail([string]$m) { Write-Err $m; Wait-Key; exit 1 }

if (-not (Test-IsAdmin)) { Fail (T 'common.needAdmin') }

Write-Step (T 'ic.step1')
$build = [Environment]::OSVersion.Version.Build
if (-not [Environment]::Is64BitOperatingSystem) { Fail (T 'inst.only64') }
if ($build -lt 18362) { Fail (T 'ic.needBuild' $build) }
$arch = Get-Arch
Write-Ok (T 'ic.sysOk' $build $arch)

Write-Step (T 'ic.step2')
$exe = Get-UsbipExe
if ($exe) {
    Write-Ok (T 'inst.already' $exe)
} else {
    Install-ViaWinget 'vadimgrn.usbip-win2'
    $exe = Get-UsbipExe
    if (-not $exe) {
        Write-Warn2 (T 'inst.wingetFail')
        try {
            $setup = Get-GitHubAsset 'vadimgrn/usbip-win2' @("(?i)$arch.*\.exe$") -AllowPrerelease
            $p = Start-Process $setup -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-' -Wait -PassThru
            if ($p.ExitCode -ne 0) { Write-Warn2 (T 'inst.exitCode' $p.ExitCode) }
        } catch { Write-Err (T 'inst.dlFail' $_.Exception.Message) }
        $exe = Get-UsbipExe
    }
    if (-not $exe) { Fail (T 'ic.manual') }
    Write-Ok (T 'inst.done' $exe)
}

Write-Host ""
Write-Ok (T 'ic.finished')
Start-Sleep -Seconds 3
exit 0
