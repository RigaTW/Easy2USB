# Easy2USB 共用函式
. "$PSScriptRoot\Lang.ps1"
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

function Test-IsAdmin {
    $p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Write-Step([string]$m) { Write-Host ""; Write-Host "==> $m" -ForegroundColor Cyan }
function Write-Ok([string]$m)   { Write-Host "  [OK] $m" -ForegroundColor Green }
function Write-Warn2([string]$m){ Write-Host "  [!]  $m" -ForegroundColor Yellow }
function Write-Err([string]$m)  { Write-Host "  [X]  $m" -ForegroundColor Red }
function Wait-Key { Write-Host ""; [void](Read-Host (T 'common.pressEnter')) }

function Get-Arch {
    if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64' -or $env:PROCESSOR_ARCHITEW6432 -eq 'ARM64') { return 'arm64' }
    return 'x64'
}

# Hyper-V 內部交換器（含 Default Switch）在主機上的網卡名稱；外部交換器等於實體區網，不列入
function Get-HyperVHostAdapters {
    $names = @()
    if (Get-Command Get-VMSwitch -ErrorAction SilentlyContinue) {
        try {
            $names = @(Get-VMSwitch -ErrorAction Stop | Where-Object { $_.SwitchType -eq 'Internal' } |
                ForEach-Object { "vEthernet ($($_.Name))" })
        } catch {}
    }
    if (-not $names.Count) { $names = @('vEthernet (Default Switch)') }
    return @($names | Where-Object { Get-NetAdapter -Name $_ -ErrorAction SilentlyContinue })
}

# Type：LAN = 給區網其他電腦用；VM = 給 Hyper-V 虛擬機用
function Get-LocalIPv4 {
    $vm = Get-HyperVHostAdapters
    Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -notmatch '^(127\.|169\.254\.)' -and $_.InterfaceAlias -notmatch 'Loopback|WSL' } |
        ForEach-Object {
            $t = if ($vm -contains $_.InterfaceAlias) { 'VM' } else { 'LAN' }
            [pscustomobject]@{ InterfaceAlias = $_.InterfaceAlias; IPAddress = $_.IPAddress; Type = $t }
        }
}

# 允許 Hyper-V 虛擬機連入：只開在內部虛擬交換器上，且只允許同網段
function Enable-HyperVFirewall {
    $aliases = Get-HyperVHostAdapters
    Remove-NetFirewallRule -DisplayName $FwRuleNameVM -ErrorAction SilentlyContinue
    if (-not $aliases.Count) {
        Write-Warn2 (T 'hv.noSwitch1')
        Write-Warn2 (T 'hv.noSwitch2')
        return
    }
    New-NetFirewallRule -DisplayName $FwRuleNameVM -Direction Inbound -Protocol TCP -LocalPort 3240 `
        -Action Allow -Profile Any -InterfaceAlias $aliases -RemoteAddress LocalSubnet | Out-Null
    Write-Ok (T 'hv.allowed' ($aliases -join ', '))
}

function Test-HyperVPresent {
    return [bool](Get-Service vmms -ErrorAction SilentlyContinue)
}

function Install-ViaWinget([string]$Id) {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Warn2 (T 'common.noWinget')
        return
    }
    Write-Host ('  ' + (T 'common.winget' $Id))
    & winget install --id $Id -e --silent --accept-package-agreements --accept-source-agreements
}

# 從 GitHub Releases 下載第一個符合條件的安裝檔，Patterns 依優先順序嘗試
function Get-GitHubAsset([string]$Repo, [string[]]$Patterns, [switch]$AllowPrerelease) {
    $headers = @{ 'User-Agent' = 'Easy2USB' }
    $releases = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases?per_page=15" -Headers $headers
    foreach ($r in $releases) {
        if ($r.draft) { continue }
        if ($r.prerelease -and -not $AllowPrerelease) { continue }
        foreach ($pat in $Patterns) {
            $a = $r.assets | Where-Object { $_.name -match $pat } | Select-Object -First 1
            if ($a) {
                $out = Join-Path $env:TEMP $a.name
                Write-Host ('  ' + (T 'common.downloading' $a.name $r.tag_name))
                Invoke-WebRequest -Uri $a.browser_download_url -OutFile $out -UseBasicParsing -Headers $headers
                return $out
            }
        }
    }
    throw (T 'common.noAsset' $Repo)
}

function Get-UsbipdExe {
    $p = Join-Path $env:ProgramFiles 'usbipd-win\usbipd.exe'
    if (Test-Path $p) { return $p }
    $c = Get-Command usbipd.exe -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    return $null
}

function Get-UsbipExe {
    $p = Join-Path $env:ProgramFiles 'USBip\usbip.exe'
    if (Test-Path $p) { return $p }
    $c = Get-Command usbip.exe -ErrorAction SilentlyContinue
    if ($c) { return $c.Source }
    return $null
}

# ---------- 使用者端共用 ----------
$Script:ClientCfgDir  = Join-Path $env:APPDATA 'Easy2USB'
$Script:ClientCfgFile = Join-Path $ClientCfgDir 'client.json'
$Script:AutoTaskName  = 'Easy2USB AutoConnect'

function Load-ClientCfg {
    if (Test-Path $ClientCfgFile) {
        try {
            $j = Get-Content $ClientCfgFile -Raw -Encoding UTF8 | ConvertFrom-Json
            return [pscustomobject]@{ Server = [string]$j.Server; Devices = @($j.Devices | Where-Object { $_ }) }
        } catch {}
    }
    return [pscustomobject]@{ Server = ''; Devices = @() }
}

function Save-ClientCfg($c) {
    New-Item -ItemType Directory -Force -Path $ClientCfgDir | Out-Null
    [pscustomobject]@{ Server = $c.Server; Devices = @($c.Devices) } |
        ConvertTo-Json | Set-Content -Path $ClientCfgFile -Encoding UTF8
}

# 快速測試 TCP 連線（預設 2 秒逾時）
function Test-Port([string]$HostName, [int]$Port = 3240, [int]$TimeoutMs = 2000) {
    if (-not $HostName) { return $false }
    try {
        $c = New-Object Net.Sockets.TcpClient
        $ar = $c.BeginConnect($HostName, $Port, $null, $null)
        $ok = $ar.AsyncWaitHandle.WaitOne($TimeoutMs) -and $c.Connected
        $c.Close()
        return [bool]$ok
    } catch { return $false }
}

# 執行外部程式並取得輸出與結束代碼
# 輸出先當 UTF-8 解碼（usbipd），不是合法 UTF-8 才用系統編碼（Big5，usbip.exe）
function Convert-OutputBytes([byte[]]$Bytes) {
    if (-not $Bytes -or $Bytes.Length -eq 0) { return '' }
    try { return (New-Object System.Text.UTF8Encoding($false, $true)).GetString($Bytes) }
    catch { return [System.Text.Encoding]::Default.GetString($Bytes) }
}

# TimeoutSec 秒內沒結束就強制停止；在圖形介面中等待時，視窗仍會繼續重繪
function Invoke-Native([string]$Exe, [string[]]$ArgList, [int]$TimeoutSec = 30) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Exe
    $psi.Arguments = (@($ArgList | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -join ' ')
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    try {
        $p = [System.Diagnostics.Process]::Start($psi)
        $msOut = New-Object System.IO.MemoryStream
        $msErr = New-Object System.IO.MemoryStream
        $t1 = $p.StandardOutput.BaseStream.CopyToAsync($msOut)
        $t2 = $p.StandardError.BaseStream.CopyToAsync($msErr)
        $pump = [bool]('System.Windows.Forms.Application' -as [type])
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        while (-not $p.WaitForExit(100)) {
            if ($pump) { [System.Windows.Forms.Application]::DoEvents() }
            if ($sw.Elapsed.TotalSeconds -ge $TimeoutSec) {
                try { $p.Kill() } catch {}
                return [pscustomobject]@{ Code = -2; Out = (T 'common.timeout' $TimeoutSec); StdOut = ''; TimedOut = $true }
            }
        }
        $p.WaitForExit()
        [void]$t1.Wait(2000); [void]$t2.Wait(2000)
        $std = Convert-OutputBytes $msOut.ToArray()
        $out = $std + "`r`n" + (Convert-OutputBytes $msErr.ToArray())
        return [pscustomobject]@{ Code = $p.ExitCode; Out = $out.Trim(); StdOut = $std.Trim(); TimedOut = $false }
    } catch {
        return [pscustomobject]@{ Code = -1; Out = $_.Exception.Message; StdOut = ''; TimedOut = $false }
    }
}

# 伺服器分享出來、可以連接的裝置
function Get-RemoteDevices([string]$HostName) {
    $exe = Get-UsbipExe
    if (-not $exe) { return }
    $t = (Invoke-Native $exe @('list', '-r', $HostName) 15).Out
    foreach ($l in ($t -split "`r?`n")) {
        if ($l -match '^\s*(\d+-[\d.]+)\s*:\s*(.+?)\s*$') {
            [pscustomobject]@{ BusId = $Matches[1]; Desc = $Matches[2] }
        }
    }
}

# 這台電腦目前已連接的遠端裝置
function Get-Attached {
    $exe = Get-UsbipExe
    if (-not $exe) { return }
    $t = (Invoke-Native $exe @('port') 15).Out
    foreach ($b in [regex]::Split($t, '(?m)^(?=\s*Port\s+\d+\s*:)')) {
        if ($b -notmatch '^\s*Port\s+0*(\d+)\s*:') { continue }
        $port = $Matches[1]; $bus = ''; $srv = ''; $desc = ''
        if ($b -match 'usbip://([^/\s]+)/(\S+)') { $srv = $Matches[1] -replace ':\d+$', ''; $bus = $Matches[2] }
        $lines = @($b -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
        if ($lines.Count -ge 2) { $desc = $lines[1] }
        [pscustomobject]@{ Port = $port; BusId = $bus; Server = $srv; Desc = $desc }
    }
}

# ---------- 伺服器端共用 ----------
# 讀取 usbipd 的裝置清單（優先用 usbipd state 的 JSON，舊版改解析 usbipd list）
# State：none 未分享、shared 已分享、forced 已強制分享、inuse 使用中
function Get-ServerDevices {
    $exe = Get-UsbipdExe
    if (-not $exe) { return }
    $s = $null
    $r = Invoke-Native $exe @('state') 15
    if ($r.Code -eq 0) { try { $s = $r.StdOut | ConvertFrom-Json } catch {} }
    if ($s -and $s.Devices) {
        foreach ($d in $s.Devices) {
            if (-not $d.BusId) { continue }
            $state = 'none'
            if ($d.PersistedGuid) { $state = 'shared'; if ($d.IsForced) { $state = 'forced' } }
            if ($d.ClientIPAddress) { $state = 'inuse' }
            [pscustomobject]@{ BusId = $d.BusId; Desc = [string]$d.Description; State = $state; Client = [string]$d.ClientIPAddress }
        }
        return
    }
    foreach ($l in ((Invoke-Native $exe @('list') 15).Out -split "`r?`n")) {
        if ($l -match '^\s*(\d+-[\d.]+)\s+[0-9a-fA-F]{4}:[0-9a-fA-F]{4}\s+(.+?)\s{2,}(\S.*?)\s*$') {
            $bus = $Matches[1]; $desc = $Matches[2]; $raw = $Matches[3]
            $state = if ($raw -match '^Attached') { 'inuse' } elseif ($raw -match '^Shared') { 'shared' } else { 'none' }
            [pscustomobject]@{ BusId = $bus; Desc = $desc; State = $state; Client = '' }
        }
    }
}

$Script:FwRuleName   = 'Easy2USB (TCP 3240)'
$Script:FwRuleNameVM = 'Easy2USB Hyper-V (TCP 3240)'
