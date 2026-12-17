# Easy2USB client window (use USB devices shared by another PC)
. "$PSScriptRoot\Common.ps1"
. "$PSScriptRoot\Updater.ps1"
. "$PSScriptRoot\GuiCommon.ps1"

$Bat = 'Easy2USB-Client.bat'
if (-not (Test-IsAdmin)) { Show-Msg (T 'common.needAdminBat' $Bat) 'Warning'; exit 1 }
Get-ChildItem -Path $AppRoot -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

$W = 1040; $H = 664
$form = New-MainForm (T 'c.window' $AppVersion) $W $H
$Script:Suppress = $false

function Measure-W([string]$Text, $Font) { return [System.Windows.Forms.TextRenderer]::MeasureText($Text, $Font).Width }

# ---------- header ----------
[void](New-Lbl $form (T 'c.title') 24 18 520 36 $F.H1)
$btnMenu = New-Btn $form ([string][char]0xE700) ($W - 24 - 40) 20 40 36 -Font $F.IconS
$autoW = (Measure-W (T 'c.auto') $F.Body) + 48
$boxAuto = Add-Ctl $form 'Panel' ($W - 24 - 40 - 10 - $autoW) 20 $autoW 36 @{ BackColor = $Col.Card; BorderStyle = 'FixedSingle' }
$chkAuto = Add-Ctl $boxAuto 'CheckBox' 12 4 ($autoW - 16) 26 @{ Text = (T 'c.auto'); BackColor = $Col.Card }
$btnUpdate = New-Btn $form '' 0 20 10 36
$btnUpdate.BackColor = $Col.AmberBg; $btnUpdate.ForeColor = $Col.Amber; $btnUpdate.FlatAppearance.BorderSize = 0
$btnUpdate.FlatAppearance.MouseOverBackColor = C '#FFE6BF'; $btnUpdate.Font = $F.Bold
$btnUpdate.Tag = $boxAuto.Left - 10

$menu = New-Object System.Windows.Forms.ContextMenuStrip
$miRepair = $menu.Items.Add((T 'g.menu.repair'))
$miForget = $menu.Items.Add((T 'c.menu.forget'))
[void]$menu.Items.Add('-')
Add-LanguageMenu $menu $form $Bat
$miCheck  = $menu.Items.Add((T 'g.menu.check'))
$miGitHub = $menu.Items.Add((T 'g.menu.github'))
$miAbout  = $menu.Items.Add((T 'g.menu.about'))
[void]$menu.Items.Add('-')
$miRemove = $menu.Items.Add((T 'c.menu.remove'))
$btnMenu.Add_Click({ $menu.Show($btnMenu, 0, $btnMenu.Height) })

# ---------- not installed ----------
$pnlSetup = New-Card $form 24 72 ($W - 48) ($H - 96)
[void](New-Lbl $pnlSetup (T 'c.setup.title') 0 150 ($W - 48) 40 $F.H1 $null 'MiddleCenter')
[void](New-Lbl $pnlSetup (T 'c.setup.body') 40 196 ($W - 128) 56 $F.Body $Col.Muted 'MiddleCenter')
$btnInstall = New-Btn $pnlSetup (T 'g.install') ([int](($W - 48 - 200) / 2)) 274 200 48 -Primary -Font $F.H2

# ---------- server bar ----------
$cardSrv = New-Card $form 24 72 ($W - 48) 68
$srvLblW = (Measure-W (T 'c.server') $F.Bold) + 12
[void](New-Lbl $cardSrv (T 'c.server') 18 0 $srvLblW 68 $F.Bold)
$txtX = 18 + $srvLblW + 6
$btnConnect = New-Btn $cardSrv (T 'c.connect') 656 15 104 38 -Primary -Font $F.Bold
$txtServer = Add-Ctl $cardSrv 'TextBox' $txtX 19 ($btnConnect.Left - 12 - $txtX) 30 @{ Font = $F.Mono; BorderStyle = 'FixedSingle' }
$pillConn = New-Pill $cardSrv (T 'c.conn.unset') 776 23 $Col.Gray $Col.GrayBg
$lblSrvHint = New-Lbl $cardSrv '' 776 46 210 18 $F.Small $Col.Muted

# ---------- left: devices on the server ----------
$cardRemote = New-Card $form 24 156 556 ($H - 156 - 24)
$rw = $cardRemote.Width
$remHead = T 'c.remote.head'
$lblRemHead = New-Lbl $cardRemote $remHead 18 14 ((Measure-W $remHead $F.H2) + 6) 28 $F.H2
$lblRemoteN = New-Lbl $cardRemote '' ($lblRemHead.Right + 6) 14 160 28 $F.Small $Col.Muted
$btnList = New-Btn $cardRemote ([string][char]0xE72C) ($rw - 18 - 36) 12 36 34 -Font $F.IconS
[void](Add-Ctl $cardRemote 'Panel' 1 56 ($rw - 2) 1 @{ BackColor = $Col.Line })
$flowRemote = Add-Ctl $cardRemote 'FlowLayoutPanel' 1 57 ($rw - 2) ($cardRemote.Height - 57 - 40) @{ FlowDirection = 'TopDown'; WrapContents = $false; AutoScroll = $true; BackColor = $Col.Card }
$footR = Add-Ctl $cardRemote 'Panel' 1 ($cardRemote.Height - 40) ($rw - 2) 39 @{ BackColor = $Col.Footer }
[void](New-Lbl $footR (T 'c.remote.footer') 17 0 ($rw - 40) 39 $F.Small $Col.Muted)

# ---------- right: in use on this PC ----------
$cardMine = New-Card $form 596 156 420 ($H - 156 - 24)
$mw = $cardMine.Width; $mh = $cardMine.Height
$mineHead = T 'c.mine.head'
$lblMineHead = New-Lbl $cardMine $mineHead 18 14 ((Measure-W $mineHead $F.H2) + 6) 28 $F.H2
$lblMineN = New-Lbl $cardMine '' ($lblMineHead.Right + 6) 14 120 28 $F.Small $Col.Muted
[void](Add-Ctl $cardMine 'Panel' 1 56 ($mw - 2) 1 @{ BackColor = $Col.Line })
$flowMine = Add-Ctl $cardMine 'FlowLayoutPanel' 1 57 ($mw - 2) ($mh - 57 - 150) @{ FlowDirection = 'TopDown'; WrapContents = $false; AutoScroll = $true; BackColor = $Col.Card }
[void](Add-Ctl $cardMine 'Panel' 1 ($mh - 150) ($mw - 2) 1 @{ BackColor = $Col.Line })
$lblRemember = New-Lbl $cardMine '' 18 ($mh - 140) ($mw - 36) 24 $F.Small $Col.Muted
$btnReconnect = New-Btn $cardMine (T 'c.reconnect') 18 ($mh - 110) ($mw - 36) 46 -Primary -Font $F.H2
$btnDetachAll = New-Btn $cardMine (T 'c.detachAll') 18 ($mh - 56) ($mw - 36) 38

# ---------- rows ----------
function New-RemoteRow($d, [int]$RowW) {
    $row = New-Object System.Windows.Forms.Panel
    $row.Size = New-Object System.Drawing.Size($RowW, 62); $row.Margin = New-Object System.Windows.Forms.Padding(0); $row.BackColor = $Col.Card
    Add-BottomLine $row
    [void](New-IconBox $row (Get-DeviceGlyph $d.Desc) 16 13 $Col.Gray $Col.GrayBg)
    $b = New-Btn $row (T 'c.attach') ($RowW - 16 - 92) 14 92 34 -Primary
    $b.Tag = $d.BusId
    $b.Add_Click({ param($s, $e) Invoke-Attach $s.Tag })
    $nameW = $RowW - 16 - 92 - 12 - 64
    [void](New-Lbl $row $d.Desc 64 10 $nameW 22 $F.Bold)
    [void](New-Lbl $row "BUSID $($d.BusId)" 64 32 $nameW 20 $F.Small $Col.Muted)
    return $row
}

function New-MineRow($a, [int]$RowW, [bool]$Remembered) {
    $row = New-Object System.Windows.Forms.Panel
    $row.Size = New-Object System.Drawing.Size($RowW, 88); $row.Margin = New-Object System.Windows.Forms.Padding(0); $row.BackColor = $Col.RowHi
    Add-BottomLine $row
    [void](New-IconBox $row (Get-DeviceGlyph $a.Desc) 16 12 $Col.Blue $Col.BlueBg)
    $b = New-Btn $row (T 'c.detach') ($RowW - 16 - 100) 13 100 34
    $b.Tag = $a.Port
    $b.Add_Click({ param($s, $e) Invoke-Detach $s.Tag })
    $nameW = $RowW - 16 - 100 - 12 - 64
    $desc = if ($a.Desc) { $a.Desc } else { T 'c.port' $a.Port }
    [void](New-Lbl $row $desc 64 8 $nameW 22 $F.Bold)
    $from = if ($a.Server) { T 'c.from' $a.Server } else { '' }
    [void](New-Lbl $row "BUSID $($a.BusId)$from" 64 30 $nameW 20 $F.Small $Col.Muted)
    if ($a.BusId) {
        $c = Add-Ctl $row 'CheckBox' 64 54 ($RowW - 80) 26 @{ Text = (T 'c.remember'); Checked = $Remembered; Font = $F.Small; ForeColor = $Col.Gray; BackColor = $Col.RowHi; Tag = $a.BusId }
        $c.Add_CheckedChanged({ param($s, $e) Set-Remembered $s.Tag $s.Checked })
    }
    return $row
}

function Fill-Flow($Flow, $Items, [int]$RowH, [scriptblock]$Make, [string]$EmptyText) {
    $Flow.SuspendLayout()
    Clear-Children $Flow
    $w = $Flow.ClientSize.Width
    if (@($Items).Count * $RowH -gt $Flow.Height) { $w -= [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth }
    if (-not @($Items).Count) {
        $l = New-Object System.Windows.Forms.Label
        $l.Size = New-Object System.Drawing.Size($w, 110); $l.Text = $EmptyText; $l.TextAlign = 'MiddleCenter'; $l.ForeColor = $Col.Muted
        $Flow.Controls.Add($l)
    }
    foreach ($it in @($Items)) { $Flow.Controls.Add((& $Make $it $w)) }
    $Flow.ResumeLayout()
}

function Get-RememberedText($cfg) {
    $list = if ($cfg.Devices.Count) { $cfg.Devices -join (T 'c.sep') } else { T 'c.none' }
    return (T 'c.remembered' $list)
}

# ---------- refresh ----------
function Refresh-Mine {
    $cfg = Load-ClientCfg
    $att = @(Get-Attached)
    $lblMineN.Text = T 'c.mine.count' $att.Count
    Fill-Flow $flowMine $att 88 { param($a, $w) New-MineRow $a $w ($cfg.Devices -contains $a.BusId) } (T 'c.empty.mine')
    $lblRemember.Text = Get-RememberedText $cfg
    $btnReconnect.Enabled = [bool]$cfg.Devices.Count
    $btnDetachAll.Enabled = [bool]$att.Count
    return $att
}

function Refresh-Remote {
    $cfg = Load-ClientCfg
    if (-not $cfg.Server) {
        Set-Pill $pillConn (T 'c.conn.unset') $Col.Gray $Col.GrayBg; $lblSrvHint.Text = T 'c.hint.enter'
        $lblRemoteN.Text = ''
        Fill-Flow $flowRemote @() 62 {} (T 'c.empty.unset')
        return
    }
    if (-not (Test-Port $cfg.Server)) {
        Set-Pill $pillConn (T 'c.conn.down') $Col.Red $Col.RedBg; $lblSrvHint.Text = T 'c.hint.noReply'
        $lblRemoteN.Text = ''
        Fill-Flow $flowRemote @() 62 {} (T 'c.empty.down' $cfg.Server)
        return
    }
    Set-Pill $pillConn (T 'c.conn.up') $Col.Green $Col.GreenBg; $lblSrvHint.Text = ''
    $list = @(Get-RemoteDevices $cfg.Server)
    $lblRemoteN.Text = T 'c.remote.count' $list.Count
    Fill-Flow $flowRemote $list 62 { param($d, $w) New-RemoteRow $d $w } (T 'c.empty.none')
}

function Refresh-All {
    $installed = [bool](Get-UsbipExe)
    $pnlSetup.Visible = -not $installed
    foreach ($c in @($cardSrv, $cardRemote, $cardMine, $boxAuto)) { $c.Visible = $installed }
    $miRepair.Enabled = $installed; $miRemove.Enabled = $installed
    if (-not $installed) { return }
    $cfg = Load-ClientCfg
    if (-not $txtServer.Focused) { $txtServer.Text = $cfg.Server }
    $Script:Suppress = $true
    $chkAuto.Checked = [bool](Get-ScheduledTask -TaskName $AutoTaskName -ErrorAction SilentlyContinue)
    $Script:Suppress = $false
    [void](Refresh-Mine)
    Refresh-Remote
}

# ---------- actions ----------
function Set-Remembered([string]$Bus, [bool]$On) {
    $cfg = Load-ClientCfg
    if ($On) { $cfg.Devices = @(@($cfg.Devices) + $Bus | Select-Object -Unique) }
    else { $cfg.Devices = @($cfg.Devices | Where-Object { $_ -ne $Bus }) }
    Save-ClientCfg $cfg
    $lblRemember.Text = Get-RememberedText $cfg
    $btnReconnect.Enabled = [bool]$cfg.Devices.Count
}

function Attach-One([string]$Bus) {
    $cfg = Load-ClientCfg
    $r = Invoke-Native (Get-UsbipExe) @('attach', '-r', $cfg.Server, '-b', $Bus) 30
    if ($r.Code -eq 0) { Set-Remembered $Bus $true; return $null }
    return "${Bus}: $($r.Out)"
}

function Invoke-Attach([string]$Bus) {
    $err = Use-Busy $form { Attach-One $Bus }
    Use-Busy $form { Refresh-All }
    if ($err) { Show-Msg (T 'c.attachFailed' $err) 'Error' }
}

function Invoke-Detach([string]$Port) {
    Use-Busy $form { [void](Invoke-Native (Get-UsbipExe) @('detach', '-p', $Port) 15); Refresh-All }
}

$btnConnect.Add_Click({
    $h = $txtServer.Text.Trim()
    if (-not $h) { Show-Msg (T 'c.needServer'); return }
    $cfg = Load-ClientCfg
    if ($cfg.Server -ne $h) { $cfg.Server = $h; Save-ClientCfg $cfg }
    Use-Busy $form { Refresh-Remote }
})
$txtServer.Add_KeyDown({ param($s, $e) if ($e.KeyCode -eq 'Enter') { $e.SuppressKeyPress = $true; $btnConnect.PerformClick() } })
$btnList.Add_Click({ Use-Busy $form { Refresh-All } })

$btnReconnect.Add_Click({
    $cfg = Load-ClientCfg
    if (-not (Test-Port $cfg.Server)) { Show-Msg (T 'c.cantReach' $cfg.Server) 'Warning'; return }
    $errs = Use-Busy $form {
        $have = @(Get-Attached | ForEach-Object { $_.BusId })
        foreach ($b in $cfg.Devices) { if ($have -notcontains $b) { Attach-One $b } }
    }
    Use-Busy $form { Refresh-All }
    $errs = @($errs | Where-Object { $_ })
    if ($errs.Count) { Show-Msg (T 'c.someFailed' ($errs -join "`r`n")) 'Warning' }
})

$btnDetachAll.Add_Click({
    Use-Busy $form {
        foreach ($a in (Get-Attached)) { [void](Invoke-Native (Get-UsbipExe) @('detach', '-p', $a.Port) 15) }
        Refresh-All
    }
})

$chkAuto.Add_CheckedChanged({
    if ($Script:Suppress) { return }
    if ($chkAuto.Checked) {
        try {
            $user = "$env:USERDOMAIN\$env:USERNAME"
            $script = Join-Path $PSScriptRoot 'Client-AutoConnect.ps1'
            $act = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$script`""
            $trg = New-ScheduledTaskTrigger -AtLogOn -User $user
            $prn = New-ScheduledTaskPrincipal -UserId $user -RunLevel Highest -LogonType Interactive
            $set = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
            Register-ScheduledTask -TaskName $AutoTaskName -Action $act -Trigger $trg -Principal $prn -Settings $set -Force | Out-Null
        } catch { Show-Msg (T 'c.autoFailed' $_.Exception.Message) 'Error' }
    } else { Unregister-ScheduledTask -TaskName $AutoTaskName -Confirm:$false -ErrorAction SilentlyContinue }
    $Script:Suppress = $true
    $chkAuto.Checked = [bool](Get-ScheduledTask -TaskName $AutoTaskName -ErrorAction SilentlyContinue)
    $Script:Suppress = $false
})

function Invoke-Install {
    $script = Join-Path $PSScriptRoot 'Install-Client.ps1'
    $code = Start-AndWait $form 'powershell.exe' "-NoProfile -ExecutionPolicy Bypass -File `"$script`""
    Use-Busy $form { Refresh-All }
    if ($code -eq 0) { Show-Msg (T 'c.installed') }
}
$btnInstall.Add_Click({ Invoke-Install })
$miRepair.Add_Click({ Invoke-Install })
$miForget.Add_Click({ $cfg = Load-ClientCfg; $cfg.Devices = @(); Save-ClientCfg $cfg; Use-Busy $form { Refresh-All } })
$miCheck.Add_Click({ Invoke-UpdateCheck })
$miGitHub.Add_Click({ Open-ProjectPage })
$miAbout.Add_Click({ Show-About (T 'g.side.client') })
$miRemove.Add_Click({
    if (-not (Ask-YesNo (T 'c.remove.confirm'))) { return }
    Use-Busy $form { foreach ($a in (Get-Attached)) { [void](Invoke-Native (Get-UsbipExe) @('detach', '-p', $a.Port) 15) } }
    Unregister-ScheduledTask -TaskName $AutoTaskName -Confirm:$false -ErrorAction SilentlyContinue
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        [void](Start-AndWait $form 'winget.exe' 'uninstall --id vadimgrn.usbip-win2 -e --silent')
    }
    if (Get-UsbipExe) { Show-Msg (T 'c.remove.manual'); Start-Process appwiz.cpl }
    else { Show-Msg (T 'c.removed') }
    Use-Busy $form { Refresh-All }
})

Initialize-UpdateUi $form $btnUpdate $Bat
$form.Add_Shown({ Use-Busy $form { Refresh-All } })
try { [void]$form.ShowDialog() }
catch { Show-Msg (T 'common.error' $_.Exception.Message) 'Error' }
