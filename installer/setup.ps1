# Easy2USB setup helper. Embedded in Easy2USB.exe and run in a visible console.
#   -Side server|client   -Lang en|zh-TW   [-Uninstall] [-AllowHyperV] [-SetPrivate]
param(
    [ValidateSet('server', 'client')][string]$Side = 'server',
    [string]$Lang = 'en',
    [switch]$Uninstall,
    [switch]$AllowHyperV,
    [switch]$SetPrivate
)
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

$M = @{
'en' = @{
    title_s = 'Easy2USB - server setup'; title_c = 'Easy2USB - client setup'
    only64 = 'Only 64-bit Windows is supported'; needBuild = 'Windows 10 1903 (build 18362) or later is required; this PC is build {0}'
    step_install = 'Installing {0}'; already = 'Already installed: {0}'; winget = 'Installing {0} with winget ...'
    noWinget = 'winget is not available on this PC'; wingetFail = "winget didn't work, downloading from GitHub instead ..."
    downloading = 'Downloading {0} ({1}) ...'; dlFail = 'Download or install failed: {0}'; exitCode = 'Installer exit code {0}'
    done = 'Installed: {0}'; manual = 'Installation failed. Please download and install it manually from {0}'
    step_svc = 'Starting the usbipd service (starts with Windows)'; svcOk = 'Service is running'
    svcFail = "Couldn't start the service: {0} (a restart usually fixes this)"
    step_fw = 'Setting up the firewall'; fwOk = 'LAN rule ready (same subnet only)'; private = 'Changed public networks to private'
    hvOk = 'Hyper-V VMs can connect through: {0}'; hvNone = 'No Hyper-V internal switch found'
    step_remove = 'Uninstalling {0}'; removed = 'Uninstalled'; finished = 'All done. This window will close.'
    failed = 'Setup did not finish. Press Enter to close.'
}
'zh-TW' = @{
    title_s = 'Easy2USB - 伺服器端安裝'; title_c = 'Easy2USB - 使用者端安裝'
    only64 = '只支援 64 位元 Windows'; needBuild = '需要 Windows 10 1903（組建 18362）以上，目前是 {0}'
    step_install = '安裝 {0}'; already = '已經安裝：{0}'; winget = '使用 winget 安裝 {0} ...'
    noWinget = '這台電腦沒有 winget'; wingetFail = 'winget 安裝沒有成功，改從 GitHub 下載 ...'
    downloading = '下載 {0} ({1}) ...'; dlFail = '下載或安裝失敗：{0}'; exitCode = '安裝程式結束代碼 {0}'
    done = '安裝完成：{0}'; manual = '安裝失敗。請到 {0} 手動下載安裝。'
    step_svc = '啟動 usbipd 服務（開機自動啟動）'; svcOk = '服務執行中'
    svcFail = '服務啟動失敗：{0}（重開機後通常就會正常）'
    step_fw = '設定防火牆'; fwOk = '區網連入規則已就緒（只允許同網段）'; private = '已把公用網路改成私人網路'
    hvOk = '已允許 Hyper-V 虛擬機從這些網卡連入：{0}'; hvNone = '找不到 Hyper-V 內部虛擬交換器'
    step_remove = '解除安裝 {0}'; removed = '已解除安裝'; finished = '完成，這個視窗會自動關閉。'
    failed = '沒有完成。按 Enter 關閉。'
}
}
if (-not $M.ContainsKey($Lang)) { $Lang = 'en' }
function T([string]$k) { $s = $M[$Lang][$k]; if ($args.Count) { $s -f $args } else { $s } }
function Step([string]$m) { Write-Host ''; Write-Host "==> $m" -ForegroundColor Cyan }
function Ok([string]$m)   { Write-Host "  [OK] $m" -ForegroundColor Green }
function Warn([string]$m) { Write-Host "  [!]  $m" -ForegroundColor Yellow }
function Err([string]$m)  { Write-Host "  [X]  $m" -ForegroundColor Red }
function Fail([string]$m) { Err $m; Write-Host ''; [void](Read-Host (T 'failed')); exit 1 }

$FwRule = 'Easy2USB (TCP 3240)'
$FwRuleVM = 'Easy2USB Hyper-V (TCP 3240)'
$Host.UI.RawUI.WindowTitle = if ($Side -eq 'server') { T 'title_s' } else { T 'title_c' }

function Get-Arch { if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64' -or $env:PROCESSOR_ARCHITEW6432 -eq 'ARM64') { 'arm64' } else { 'x64' } }
function Find-Exe([string]$rel, [string]$name) {
    $p = Join-Path $env:ProgramFiles $rel
    if (Test-Path $p) { return $p }
    $c = Get-Command $name -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    return $null
}
function Get-GitHubAsset([string]$Repo, [string[]]$Patterns, [switch]$AllowPrerelease) {
    $h = @{ 'User-Agent' = 'Easy2USB' }
    $releases = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases?per_page=15" -Headers $h
    foreach ($r in $releases) {
        if ($r.draft -or ($r.prerelease -and -not $AllowPrerelease)) { continue }
        foreach ($pat in $Patterns) {
            $a = $r.assets | Where-Object { $_.name -match $pat } | Select-Object -First 1
            if ($a) {
                $out = Join-Path $env:TEMP $a.name
                Write-Host ('  ' + (T 'downloading' $a.name $r.tag_name))
                Invoke-WebRequest -Uri $a.browser_download_url -OutFile $out -UseBasicParsing -Headers $h
                return $out
            }
        }
    }
    throw "no asset in $Repo"
}
function Winget-Install([string]$Id) {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Warn (T 'noWinget'); return }
    Write-Host ('  ' + (T 'winget' $Id))
    & winget install --id $Id -e --silent --accept-package-agreements --accept-source-agreements
}

if ($Side -eq 'server') {
    $rel = 'usbipd-win\usbipd.exe'; $name = 'usbipd.exe'; $pkg = 'usbipd-win'; $wid = 'dorssel.usbipd-win'
    $page = 'https://github.com/dorssel/usbipd-win/releases'
} else {
    $rel = 'USBip\usbip.exe'; $name = 'usbip.exe'; $pkg = 'usbip-win2'; $wid = 'vadimgrn.usbip-win2'
    $page = 'https://github.com/vadimgrn/usbip-win2/releases'
}

# ---------------- uninstall ----------------
if ($Uninstall) {
    Step (T 'step_remove' $pkg)
    $exe = Find-Exe $rel $name
    if ($Side -eq 'server') {
        if ($exe) { & $exe unbind --all 2>$null }
        Remove-NetFirewallRule -DisplayName $FwRule -ErrorAction SilentlyContinue
        Remove-NetFirewallRule -DisplayName $FwRuleVM -ErrorAction SilentlyContinue
    } else {
        Unregister-ScheduledTask -TaskName 'Easy2USB AutoConnect' -Confirm:$false -ErrorAction SilentlyContinue
    }
    if (Get-Command winget -ErrorAction SilentlyContinue) { & winget uninstall --id $wid -e --silent }
    if (Find-Exe $rel $name) { Start-Process appwiz.cpl; Fail (T 'manual' 'Programs and Features / 程式和功能') }
    Ok (T 'removed'); Start-Sleep -Seconds 2; exit 0
}

# ---------------- install ----------------
if (-not [Environment]::Is64BitOperatingSystem) { Fail (T 'only64') }
if ($Side -eq 'client') {
    $build = [Environment]::OSVersion.Version.Build
    if ($build -lt 18362) { Fail (T 'needBuild' $build) }
}

Step (T 'step_install' $pkg)
$exe = Find-Exe $rel $name
if ($exe) {
    Ok (T 'already' $exe)
} else {
    Winget-Install $wid
    $exe = Find-Exe $rel $name
    if (-not $exe) {
        Warn (T 'wingetFail')
        try {
            $arch = Get-Arch
            if ($Side -eq 'server') {
                $file = Get-GitHubAsset 'dorssel/usbipd-win' @("(?i)$arch\.msi$", '(?i)\.msi$')
                $p = Start-Process msiexec.exe -ArgumentList "/i `"$file`" /qn /norestart" -Wait -PassThru
                if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 3010) { throw (T 'exitCode' $p.ExitCode) }
            } else {
                $file = Get-GitHubAsset 'vadimgrn/usbip-win2' @("(?i)$arch.*\.exe$") -AllowPrerelease
                $p = Start-Process $file -ArgumentList '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP-' -Wait -PassThru
                if ($p.ExitCode -ne 0) { Warn (T 'exitCode' $p.ExitCode) }
            }
        } catch { Err (T 'dlFail' $_.Exception.Message) }
        $exe = Find-Exe $rel $name
    }
    if (-not $exe) { Fail (T 'manual' $page) }
    Ok (T 'done' $exe)
}

if ($Side -eq 'server') {
    Step (T 'step_svc')
    try {
        Set-Service -Name usbipd -StartupType Automatic -ErrorAction Stop
        Start-Service -Name usbipd -ErrorAction Stop
        Ok (T 'svcOk')
    } catch { Warn (T 'svcFail' $_.Exception.Message) }

    Step (T 'step_fw')
    if (-not (Get-NetFirewallRule -DisplayName $FwRule -ErrorAction SilentlyContinue)) {
        New-NetFirewallRule -DisplayName $FwRule -Direction Inbound -Protocol TCP -LocalPort 3240 `
            -Action Allow -Profile Domain,Private -RemoteAddress LocalSubnet | Out-Null
    }
    Ok (T 'fwOk')
    if ($SetPrivate) {
        Get-NetConnectionProfile | Where-Object { $_.NetworkCategory -eq 'Public' } | Set-NetConnectionProfile -NetworkCategory Private
        Ok (T 'private')
    }
    if ($AllowHyperV) {
        $vm = @()
        if (Get-Command Get-VMSwitch -ErrorAction SilentlyContinue) {
            try { $vm = @(Get-VMSwitch -ErrorAction Stop | Where-Object { $_.SwitchType -eq 'Internal' } | ForEach-Object { "vEthernet ($($_.Name))" }) } catch {}
        }
        if (-not $vm.Count) { $vm = @('vEthernet (Default Switch)') }
        $vm = @($vm | Where-Object { Get-NetAdapter -Name $_ -ErrorAction SilentlyContinue })
        Remove-NetFirewallRule -DisplayName $FwRuleVM -ErrorAction SilentlyContinue
        if ($vm.Count) {
            New-NetFirewallRule -DisplayName $FwRuleVM -Direction Inbound -Protocol TCP -LocalPort 3240 `
                -Action Allow -Profile Any -InterfaceAlias $vm -RemoteAddress LocalSubnet | Out-Null
            Ok (T 'hvOk' ($vm -join ', '))
        } else { Warn (T 'hvNone') }
    }
}

Write-Host ''
Ok (T 'finished')
Start-Sleep -Seconds 3
exit 0
