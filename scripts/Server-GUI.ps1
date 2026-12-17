# Easy2USB server window (share this PC's USB devices)
. "$PSScriptRoot\Common.ps1"
. "$PSScriptRoot\Updater.ps1"
. "$PSScriptRoot\GuiCommon.ps1"

$Bat = 'Easy2USB-Server.bat'
if (-not (Test-IsAdmin)) { Show-Msg (T 'common.needAdminBat' $Bat) 'Warning'; exit 1 }
Get-ChildItem -Path $AppRoot -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

$W = 1040; $H = 664
$form = New-MainForm (T 's.window' $AppVersion) $W $H
$Script:Filter = 'all'
$Script:Suppress = $false

function Measure-W([string]$Text, $Font) { return [System.Windows.Forms.TextRenderer]::MeasureText($Text, $Font).Width }

# ---------- header ----------
$titleText = T 's.title'
$lblTitle = New-Lbl $form $titleText 24 18 ((Measure-W $titleText $F.H1) + 8) 36 $F.H1
$pillSvc  = New-Pill $form (T 's.checking') ($lblTitle.Right + 8) 26 $Col.Gray $Col.GrayBg
$btnMenu  = New-Btn $form ([string][char]0xE713) ($W - 24 - 40) 20 40 36 -Font $F.IconS
$refreshW = [Math]::Max(104, (Measure-W (T 's.refresh') $F.Body) + 32)
$btnRefresh = New-Btn $form (T 's.refresh') ($W - 24 - 40 - 10 - $refreshW) 20 $refreshW 36
$btnUpdate = New-Btn $form '' 0 20 10 36
$btnUpdate.BackColor = $Col.AmberBg; $btnUpdate.ForeColor = $Col.Amber; $btnUpdate.FlatAppearance.BorderSize = 0
$btnUpdate.FlatAppearance.MouseOverBackColor = C '#FFE6BF'; $btnUpdate.Font = $F.Bold
$btnUpdate.Tag = $btnRefresh.Left - 10

$menu = New-Object System.Windows.Forms.ContextMenuStrip
$miRestart = $menu.Items.Add((T 's.menu.restart'))
$miRepair  = $menu.Items.Add((T 'g.menu.repair'))
[void]$menu.Items.Add('-')
Add-LanguageMenu $menu $form $Bat
$miCheck   = $menu.Items.Add((T 'g.menu.check'))
$miGitHub  = $menu.Items.Add((T 'g.menu.github'))
$miAbout   = $menu.Items.Add((T 'g.menu.about'))
[void]$menu.Items.Add('-')
$miRemove  = $menu.Items.Add((T 's.menu.remove'))
$btnMenu.Add_Click({ $menu.Show($btnMenu, 0, $btnMenu.Height) })

# ---------- not installed ----------
$pnlSetup = New-Card $form 24 72 ($W - 48) ($H - 96)
[void](New-Lbl $pnlSetup (T 's.setup.title') 0 150 ($W - 48) 40 $F.H1 $null 'MiddleCenter')
[void](New-Lbl $pnlSetup (T 's.setup.body') 40 196 ($W - 128) 56 $F.Body $Col.Muted 'MiddleCenter')
$btnInstall = New-Btn $pnlSetup (T 'g.install') ([int](($W - 48 - 200) / 2)) 274 200 48 -Primary -Font $F.H2

# ---------- left: addresses ----------
$cardAddr = New-Card $form 24 72 300 236
[void](New-Lbl $cardAddr (T 's.addr.head') 16 12 268 22 $F.Small $Col.Muted)
$boxName = Add-Ctl $cardAddr 'Panel' 16 40 268 46 @{ BackColor = $Col.Soft }
$lblName = New-Lbl $boxName $env:COMPUTERNAME 10 0 178 46 $F.Mono
$btnCopy = New-Btn $boxName (T 's.copy') 194 8 66 30 -Primary -Font $F.Small
$lblNote = New-Lbl $cardAddr (T 's.addr.note') 16 90 268 34 $F.Small $Col.Muted 'TopLeft'
$lblNote.AutoEllipsis = $false
$pnlIps = Add-Ctl $cardAddr 'Panel' 16 128 268 98 @{ BackColor = $Col.Card; AutoScroll = $true }

# ---------- left: who can connect ----------
$cardAllow = New-Card $form 24 322 300 122
[void](New-Lbl $cardAllow (T 's.allow.head') 16 12 268 22 $F.Small $Col.Muted)
$chkLan = Add-Ctl $cardAllow 'CheckBox' 16 40 200 32 @{ Text = (T 's.allow.lan'); Checked = $true; Enabled = $false; BackColor = $Col.Card }
[void](New-Lbl $cardAllow (T 's.allow.default') 214 40 70 32 $F.Small $Col.Muted 'MiddleRight')
$chkHyperV = Add-Ctl $cardAllow 'CheckBox' 16 76 268 32 @{ Text = (T 's.allow.hv'); BackColor = $Col.Card }

$lblTip = New-Lbl $form (T 's.tip') 28 458 292 160 $F.Small $Col.Muted 'TopLeft'
$lblTip.AutoEllipsis = $false

# ---------- right: device list ----------
$cardDev = New-Card $form 342 72 ($W - 342 - 24) ($H - 72 - 24)
$cw = $cardDev.Width
$devHead = T 's.devices'
$lblDevHead = New-Lbl $cardDev $devHead 18 14 ((Measure-W $devHead $F.H2) + 6) 28 $F.H2
$lblCount = New-Lbl $cardDev '' ($lblDevHead.Right + 6) 14 200 28 $F.Small $Col.Muted
$filterBtns = @{}
$fdefs = @(@('all', (T 's.f.all')), @('shared', (T 's.f.shared')), @('inuse', (T 's.f.inuse')))
$fw = 0; foreach ($d in $fdefs) { $fw += [Math]::Max(70, (Measure-W $d[1] $F.Bold) + 22) + 2 }
$grpFilter = Add-Ctl $cardDev 'Panel' ($cw - 18 - $fw - 4) 12 ($fw + 4) 34 @{ BackColor = $Col.GrayBg }
$fx = 3
foreach ($pair in $fdefs) {
    $bw = [Math]::Max(70, (Measure-W $pair[1] $F.Bold) + 22)
    $b = Add-Ctl $grpFilter 'Button' $fx 3 $bw 28 @{ Text = $pair[1]; Tag = $pair[0]; FlatStyle = 'Flat'; Font = $F.Small; UseVisualStyleBackColor = $false; Cursor = [System.Windows.Forms.Cursors]::Hand }
    $b.FlatAppearance.BorderSize = 0
    $b.Add_Click({ param($s, $e) $Script:Filter = $s.Tag; Render-Devices })
    $filterBtns[$pair[0]] = $b
    $fx += $bw + 2
}
[void](Add-Ctl $cardDev 'Panel' 1 56 ($cw - 2) 1 @{ BackColor = $Col.Line })
$flow = Add-Ctl $cardDev 'FlowLayoutPanel' 1 57 ($cw - 2) ($cardDev.Height - 57 - 40) @{ FlowDirection = 'TopDown'; WrapContents = $false; AutoScroll = $true; BackColor = $Col.Card }
$footer = Add-Ctl $cardDev 'Panel' 1 ($cardDev.Height - 40) ($cw - 2) 39 @{ BackColor = $Col.Footer }
[void](New-Lbl $footer (T 's.footer') 17 0 ($cw - 40) 39 $F.Small $Col.Muted)

$Script:Devices = @()

# ---------- rendering ----------
function New-DeviceRow($d, [int]$RowW) {
    $inUse = $d.State -eq 'inuse'
    $shared = $d.State -eq 'shared' -or $d.State -eq 'forced'
    $row = New-Object System.Windows.Forms.Panel
    $row.Size = New-Object System.Drawing.Size($RowW, 62)
    $row.Margin = New-Object System.Windows.Forms.Padding(0)
    $row.BackColor = if ($inUse) { $Col.RowHi } else { $Col.Card }
    Add-BottomLine $row

    if ($inUse) { $ifg = $Col.Blue; $ibg = $Col.BlueBg } elseif ($shared) { $ifg = $Col.Green; $ibg = $Col.GreenBg } else { $ifg = $Col.Gray; $ibg = $Col.GrayBg }
    [void](New-IconBox $row (Get-DeviceGlyph $d.Desc) 16 13 $ifg $ibg)

    $xMore = $RowW - 16 - 34
    $more = New-Btn $row '⋯' $xMore 14 34 34
    $more.FlatAppearance.BorderSize = 0; $more.BackColor = $row.BackColor; $more.Tag = $d.BusId
    $xAct = $xMore - 8 - 104
    if ($inUse)      { $act = New-Btn $row (T 's.btn.disconnect') $xAct 14 104 34; $act.Tag = "unbind|$($d.BusId)" }
    elseif ($shared) { $act = New-Btn $row (T 's.btn.unshare') $xAct 14 104 34; $act.Tag = "unbind|$($d.BusId)" }
    else             { $act = New-Btn $row (T 's.btn.share') $xAct 14 104 34 -Primary; $act.Tag = "bind|$($d.BusId)" }
    $act.Add_Click({ param($s, $e) $p = $s.Tag -split '\|'; Invoke-DeviceAction $p[0] $p[1] })

    switch ($d.State) {
        'inuse'  { $pt = T 's.st.inuse';  $pf = $Col.Blue;  $pb = $Col.BlueBg }
        'shared' { $pt = T 's.st.shared'; $pf = $Col.Green; $pb = $Col.GreenBg }
        'forced' { $pt = T 's.st.forced'; $pf = $Col.Green; $pb = $Col.GreenBg }
        default  { $pt = T 's.st.none';   $pf = $Col.Gray;  $pb = $Col.GrayBg }
    }
    $pill = New-Pill $row $pt 0 0 $pf $pb
    $pillX = $xAct - 12 - $pill.PreferredWidth
    if ($inUse -and $d.Client) {
        $pill.Location = New-Object System.Drawing.Point($pillX, 8)
        [void](New-Lbl $row $d.Client ($xAct - 12 - 140) 34 140 20 $F.MonoS $Col.Muted 'MiddleRight')
        $pillX = [Math]::Min($pillX, $xAct - 12 - 140)
    } else {
        $pill.Location = New-Object System.Drawing.Point($pillX, 19)
    }

    $nameW = [Math]::Max(80, $pillX - 12 - 64)
    [void](New-Lbl $row $d.Desc 64 10 $nameW 22 $F.Bold)
    [void](New-Lbl $row "BUSID $($d.BusId)" 64 32 $nameW 20 $F.Small $Col.Muted)

    $more.Add_Click({
        param($s, $e)
        $m = New-Object System.Windows.Forms.ContextMenuStrip
        $i1 = $m.Items.Add((T 's.more.force')); $i1.Tag = $s.Tag
        $i1.Add_Click({ param($s2, $e2) Invoke-DeviceAction 'force' $s2.Tag })
        $i2 = $m.Items.Add((T 's.more.copy')); $i2.Tag = $s.Tag
        $i2.Add_Click({ param($s2, $e2) [System.Windows.Forms.Clipboard]::SetText([string]$s2.Tag) })
        $m.Show($s, 0, $s.Height)
    })
    return $row
}

function Render-Devices {
    foreach ($k in $filterBtns.Keys) {
        $b = $filterBtns[$k]
        if ($k -eq $Script:Filter) { $b.BackColor = $Col.Card; $b.ForeColor = $Col.Text; $b.Font = $F.Bold }
        else { $b.BackColor = $Col.GrayBg; $b.ForeColor = $Col.Gray; $b.Font = $F.Small }
    }
    $list = @($Script:Devices)
    $sharedN = @($list | Where-Object { $_.State -ne 'none' }).Count
    $lblCount.Text = T 's.count' $list.Count $sharedN
    switch ($Script:Filter) {
        'shared' { $list = @($list | Where-Object { $_.State -ne 'none' }) }
        'inuse'  { $list = @($list | Where-Object { $_.State -eq 'inuse' }) }
    }
    $flow.SuspendLayout()
    Clear-Children $flow
    $rowW = $flow.ClientSize.Width
    if ($list.Count * 62 -gt $flow.Height) { $rowW -= [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth }
    if (-not $list.Count) {
        $msg = if ($Script:Devices.Count) { T 's.empty.filter' } else { T 's.empty.none' }
        $empty = New-Object System.Windows.Forms.Label
        $empty.Size = New-Object System.Drawing.Size($rowW, 120); $empty.Text = $msg; $empty.TextAlign = 'MiddleCenter'; $empty.ForeColor = $Col.Muted
        $flow.Controls.Add($empty)
    }
    foreach ($d in $list) { $flow.Controls.Add((New-DeviceRow $d $rowW)) }
    $flow.ResumeLayout()
}

function Render-Addresses {
    Clear-Children $pnlIps
    $y = 0
    foreach ($a in (Get-LocalIPv4)) {
        [void](New-Lbl $pnlIps $a.IPAddress 0 $y 170 26 $F.MonoS)
        if ($a.Type -eq 'VM') { $t = 'Hyper-V'; $fg = $Col.Purple; $bg = $Col.PurpleBg } else { $t = T 's.tag.lan'; $fg = $Col.Gray; $bg = $Col.GrayBg }
        $p = New-Pill $pnlIps $t 0 ($y + 3) $fg $bg
        $p.Left = 250 - $p.PreferredWidth
        $y += 30
    }
}

function Refresh-All {
    $exe = Get-UsbipdExe
    $installed = [bool]$exe
    $pnlSetup.Visible = -not $installed
    foreach ($c in @($cardAddr, $cardAllow, $cardDev, $lblTip, $btnRefresh)) { $c.Visible = $installed }
    $miRestart.Enabled = $installed; $miRemove.Enabled = $installed; $miRepair.Enabled = $installed
    if (-not $installed) { Set-Pill $pillSvc (T 's.notInstalled') $Col.Gray $Col.GrayBg; return }

    $svc = Get-Service usbipd -ErrorAction SilentlyContinue
    if ($svc -and $svc.Status -eq 'Running') { Set-Pill $pillSvc (T 's.svc.on') $Col.Green $Col.GreenBg }
    else { Set-Pill $pillSvc (T 's.svc.off') $Col.Amber $Col.AmberBg }

    Render-Addresses
    $Script:Suppress = $true
    $hv = Test-HyperVPresent
    $chkHyperV.Enabled = $hv
    $chkHyperV.Text = if ($hv) { T 's.allow.hv' } else { T 's.allow.hvOff' }
    $chkHyperV.Checked = [bool](Get-NetFirewallRule -DisplayName $FwRuleNameVM -ErrorAction SilentlyContinue)
    $Script:Suppress = $false

    $Script:Devices = @(Get-ServerDevices)
    Render-Devices
}

function Invoke-DeviceAction([string]$Op, [string]$Bus) {
    $exe = Get-UsbipdExe
    switch ($Op) {
        'bind'   { $args2 = @('bind', '--busid', $Bus) }
        'unbind' { $args2 = @('unbind', '--busid', $Bus) }
        'force'  {
            if (-not (Ask-YesNo (T 's.force.confirm' $Bus))) { return }
            $args2 = @('bind', '--busid', $Bus, '--force')
        }
    }
    $r = Use-Busy $form { Invoke-Native $exe $args2 30 }
    if ($r.Code -ne 0) {
        $hint = if ($Op -eq 'bind') { T 's.opFailed.hint' } else { '' }
        Show-Msg (T 's.opFailed' $r.Out $hint) 'Error'
    }
    Use-Busy $form { Refresh-All }
}

# ---------- events ----------
$btnRefresh.Add_Click({ Use-Busy $form { Refresh-All } })
$btnCopy.Add_Click({ [System.Windows.Forms.Clipboard]::SetText($env:COMPUTERNAME); $btnCopy.Text = T 's.copied' })

$chkHyperV.Add_CheckedChanged({
    if ($Script:Suppress) { return }
    if ($chkHyperV.Checked) {
        Enable-HyperVFirewall
        if (-not (Get-NetFirewallRule -DisplayName $FwRuleNameVM -ErrorAction SilentlyContinue)) { Show-Msg (T 's.hv.none') 'Warning' }
    } else { Remove-NetFirewallRule -DisplayName $FwRuleNameVM -ErrorAction SilentlyContinue }
    Use-Busy $form { Refresh-All }
})

function Invoke-Install {
    $argStr = ''
    if ((Test-HyperVPresent) -and (Ask-YesNo (T 's.ask.hv'))) { $argStr += ' -AllowHyperV' }
    $pub = @(Get-NetConnectionProfile -ErrorAction SilentlyContinue | Where-Object { $_.NetworkCategory -eq 'Public' })
    if ($pub.Count) {
        $names = ($pub | ForEach-Object { "  - $($_.Name)" }) -join "`r`n"
        if (Ask-YesNo (T 's.ask.private' $names)) { $argStr += ' -SetPrivate' }
    }
    $script = Join-Path $PSScriptRoot 'Install-Server.ps1'
    $code = Start-AndWait $form 'powershell.exe' "-NoProfile -ExecutionPolicy Bypass -File `"$script`"$argStr"
    Use-Busy $form { Refresh-All }
    if ($code -eq 0) { Show-Msg (T 's.installed') }
}
$btnInstall.Add_Click({ Invoke-Install })
$miRepair.Add_Click({ Invoke-Install })
$miRestart.Add_Click({ Use-Busy $form { Restart-Service usbipd -ErrorAction SilentlyContinue; Refresh-All } })
$miCheck.Add_Click({ Invoke-UpdateCheck })
$miGitHub.Add_Click({ Open-ProjectPage })
$miAbout.Add_Click({ Show-About (T 'g.side.server') })
$miRemove.Add_Click({
    if (-not (Ask-YesNo (T 's.remove.confirm'))) { return }
    $exe = Get-UsbipdExe
    if ($exe) { [void](Use-Busy $form { Invoke-Native $exe @('unbind', '--all') 30 }) }
    Remove-NetFirewallRule -DisplayName $FwRuleName -ErrorAction SilentlyContinue
    Remove-NetFirewallRule -DisplayName $FwRuleNameVM -ErrorAction SilentlyContinue
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        [void](Start-AndWait $form 'winget.exe' 'uninstall --id dorssel.usbipd-win -e --silent')
    }
    if (Get-UsbipdExe) { Show-Msg (T 's.remove.manual'); Start-Process appwiz.cpl }
    else { Show-Msg (T 's.removed') }
    Use-Busy $form { Refresh-All }
})

Initialize-UpdateUi $form $btnUpdate $Bat
$form.Add_Shown({ Use-Busy $form { Refresh-All } })
try { [void]$form.ShowDialog() }
catch { Show-Msg (T 'common.error' $_.Exception.Message) 'Error' }
