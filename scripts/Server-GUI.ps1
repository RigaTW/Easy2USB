# Easy2USB 伺服器端（把這台電腦的 USB 分享出去）
. "$PSScriptRoot\Common.ps1"
. "$PSScriptRoot\Updater.ps1"
. "$PSScriptRoot\GuiCommon.ps1"

if (-not (Test-IsAdmin)) { Show-Msg '請用系統管理員身分執行（雙擊 Easy2USB-Server.bat 會自動要求）' 'Warning'; exit 1 }
Get-ChildItem -Path $AppRoot -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

$W = 1040; $H = 664
$form = New-MainForm "Easy2USB 伺服器端  v$AppVersion" $W $H
$Script:Filter = 'all'
$Script:Suppress = $false

# ---------- 標題列 ----------
$lblTitle = New-Lbl $form '分享這台電腦的 USB' 24 18 260 36 $F.H1
$pillSvc  = New-Pill $form '檢查中…' 290 26 $Col.Gray $Col.GrayBg
$btnMenu  = New-Btn $form ([string][char]0xE713) ($W - 24 - 40) 20 40 36 -Font $F.IconS
$btnRefresh = New-Btn $form '重新整理' ($W - 24 - 40 - 10 - 104) 20 104 36
$btnUpdate = New-Btn $form '' 0 20 10 36
$btnUpdate.BackColor = $Col.AmberBg; $btnUpdate.ForeColor = $Col.Amber; $btnUpdate.FlatAppearance.BorderSize = 0
$btnUpdate.FlatAppearance.MouseOverBackColor = C '#FFE6BF'; $btnUpdate.Font = $F.Bold
$btnUpdate.Tag = $btnRefresh.Left - 10

$menu = New-Object System.Windows.Forms.ContextMenuStrip
$miRestart = $menu.Items.Add('重新啟動服務')
$miRepair  = $menu.Items.Add('重新安裝／修復')
[void]$menu.Items.Add('-')
$miCheck   = $menu.Items.Add('檢查更新')
$miGitHub  = $menu.Items.Add('GitHub 專案頁')
$miAbout   = $menu.Items.Add('關於 Easy2USB')
[void]$menu.Items.Add('-')
$miRemove  = $menu.Items.Add('解除安裝 usbipd-win')
$btnMenu.Add_Click({ $menu.Show($btnMenu, 0, $btnMenu.Height) })

# ---------- 尚未安裝 ----------
$pnlSetup = New-Card $form 24 72 ($W - 48) ($H - 96)
[void](New-Lbl $pnlSetup '還沒安裝伺服器元件' 0 150 ($W - 48) 40 $F.H1 $null 'MiddleCenter')
[void](New-Lbl $pnlSetup "按下安裝後會自動下載 usbipd-win（開源、免費），並設定好服務和防火牆。`r`n大約一分鐘，需要網路。" 0 196 ($W - 48) 50 $F.Body $Col.Muted 'MiddleCenter')
$btnInstall = New-Btn $pnlSetup '安裝' ([int](($W - 48 - 200) / 2)) 270 200 48 -Primary -Font $F.H2

# ---------- 左欄：位址 ----------
$cardAddr = New-Card $form 24 72 300 236
[void](New-Lbl $cardAddr '其他電腦輸入這個連線' 16 12 268 22 $F.Small $Col.Muted)
$boxName = Add-Ctl $cardAddr 'Panel' 16 40 268 46 @{ BackColor = $Col.Soft }
$lblName = New-Lbl $boxName $env:COMPUTERNAME 10 0 186 46 $F.Mono
$btnCopy = New-Btn $boxName '複製' 202 8 58 30 -Primary -Font $F.Small
[void](New-Lbl $cardAddr '電腦名稱重開機也不會變，虛擬機建議用這個。' 16 92 268 22 $F.Small $Col.Muted)
$pnlIps = Add-Ctl $cardAddr 'Panel' 16 122 268 104 @{ BackColor = $Col.Card; AutoScroll = $true }

# ---------- 左欄：允許連入 ----------
$cardAllow = New-Card $form 24 322 300 122
[void](New-Lbl $cardAllow '允許誰連進來' 16 12 268 22 $F.Small $Col.Muted)
$chkLan = Add-Ctl $cardAllow 'CheckBox' 16 40 200 32 @{ Text = '同一個區網'; Checked = $true; Enabled = $false; BackColor = $Col.Card }
[void](New-Lbl $cardAllow '預設' 220 40 64 32 $F.Small $Col.Muted 'MiddleRight')
$chkHyperV = Add-Ctl $cardAllow 'CheckBox' 16 76 268 32 @{ Text = 'Hyper-V 虛擬機'; BackColor = $Col.Card }

$lblTip = New-Lbl $form "小提醒`r`n• 同一個裝置同時間只能給一台用`r`n• USB 固定插同一個孔，BUSID 才不會變`r`n• 不要分享正在用的鍵盤或滑鼠" 28 458 292 100 $F.Small $Col.Muted 'TopLeft'

# ---------- 右欄：裝置清單 ----------
$cardDev = New-Card $form 342 72 ($W - 342 - 24) ($H - 72 - 24)
$cw = $cardDev.Width
[void](New-Lbl $cardDev 'USB 裝置' 18 14 100 28 $F.H2)
$lblCount = New-Lbl $cardDev '' 112 14 200 28 $F.Small $Col.Muted
$grpFilter = Add-Ctl $cardDev 'Panel' ($cw - 18 - 222) 12 222 34 @{ BackColor = $Col.GrayBg }
$filterBtns = @{}
$fx = 3
foreach ($pair in @(@('all', '全部'), @('shared', '已分享'), @('inuse', '使用中'))) {
    $b = Add-Ctl $grpFilter 'Button' $fx 3 70 28 @{ Text = $pair[1]; Tag = $pair[0]; FlatStyle = 'Flat'; Font = $F.Small; UseVisualStyleBackColor = $false; Cursor = [System.Windows.Forms.Cursors]::Hand }
    $b.FlatAppearance.BorderSize = 0
    $b.Add_Click({ param($s, $e) $Script:Filter = $s.Tag; Render-Devices })
    $filterBtns[$pair[0]] = $b
    $fx += 72
}
$sep = Add-Ctl $cardDev 'Panel' 1 56 ($cw - 2) 1 @{ BackColor = $Col.Line }
$flow = Add-Ctl $cardDev 'FlowLayoutPanel' 1 57 ($cw - 2) ($cardDev.Height - 57 - 40) @{ FlowDirection = 'TopDown'; WrapContents = $false; AutoScroll = $true; BackColor = $Col.Card }
$footer = Add-Ctl $cardDev 'Panel' 1 ($cardDev.Height - 40) ($cw - 2) 39 @{ BackColor = $Col.Footer }
[void](New-Lbl $footer '「⋯」裡有強制分享：裝置被這台電腦的程式佔用、一般分享失敗時使用。' 17 0 ($cw - 40) 39 $F.Small $Col.Muted)

$Script:Devices = @()

# ---------- 畫面更新 ----------
function New-DeviceRow($d, [int]$RowW) {
    $inUse = $d.State -eq '使用中'
    $shared = $d.State -like '已分享*'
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
    $xAct = $xMore - 8 - 96
    if ($inUse)      { $act = New-Btn $row '中斷' $xAct 14 96 34; $act.Tag = "unbind|$($d.BusId)" }
    elseif ($shared) { $act = New-Btn $row '取消分享' $xAct 14 96 34; $act.Tag = "unbind|$($d.BusId)" }
    else             { $act = New-Btn $row '分享' $xAct 14 96 34 -Primary; $act.Tag = "bind|$($d.BusId)" }
    $act.Add_Click({ param($s, $e) $p = $s.Tag -split '\|'; Invoke-DeviceAction $p[0] $p[1] })

    if ($inUse) { $pt = '使用中'; $pf = $Col.Blue; $pb = $Col.BlueBg }
    elseif ($shared) { $pt = "$($d.State)・等待連線"; $pf = $Col.Green; $pb = $Col.GreenBg }
    else { $pt = '未分享'; $pf = $Col.Gray; $pb = $Col.GrayBg }
    $pill = New-Pill $row $pt 0 0 $pf $pb
    $pillX = $xAct - 12 - $pill.PreferredWidth
    if ($inUse -and $d.Client) {
        $pill.Location = New-Object System.Drawing.Point(($xAct - 12 - $pill.PreferredWidth), 8)
        $cl = New-Lbl $row $d.Client ($xAct - 12 - 140) 34 140 20 $F.MonoS $Col.Muted 'MiddleRight'
        $pillX = [Math]::Min($pillX, $xAct - 12 - 140)
    } else {
        $pill.Location = New-Object System.Drawing.Point($pillX, 19)
    }

    $nameW = [Math]::Max(80, $pillX - 12 - 64)
    $n = New-Lbl $row $d.Desc 64 10 $nameW 22 $F.Bold
    [void](New-Lbl $row "BUSID $($d.BusId)" 64 32 $nameW 20 $F.Small $Col.Muted)

    $more.Add_Click({
        param($s, $e)
        $m = New-Object System.Windows.Forms.ContextMenuStrip
        $i1 = $m.Items.Add('強制分享'); $i1.Tag = $s.Tag
        $i1.Add_Click({ param($s2, $e2) Invoke-DeviceAction 'force' $s2.Tag })
        $i2 = $m.Items.Add('複製 BUSID'); $i2.Tag = $s.Tag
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
    $sharedN = @($list | Where-Object { $_.State -ne '未分享' }).Count
    $lblCount.Text = "$($list.Count) 個・已分享 $sharedN"
    switch ($Script:Filter) {
        'shared' { $list = @($list | Where-Object { $_.State -like '已分享*' -or $_.State -eq '使用中' }) }
        'inuse'  { $list = @($list | Where-Object { $_.State -eq '使用中' }) }
    }
    $flow.SuspendLayout()
    Clear-Children $flow
    $rowW = $flow.ClientSize.Width
    if ($list.Count * 62 -gt $flow.Height) { $rowW -= [System.Windows.Forms.SystemInformation]::VerticalScrollBarWidth }
    if (-not $list.Count) {
        $msg = if ($Script:Devices.Count) { '這個分類目前沒有裝置' } else { '沒有偵測到 USB 裝置' }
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
        if ($a.Type -eq 'VM') { $t = 'Hyper-V'; $fg = $Col.Purple; $bg = $Col.PurpleBg } else { $t = '區網'; $fg = $Col.Gray; $bg = $Col.GrayBg }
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
    if (-not $installed) { Set-Pill $pillSvc '未安裝' $Col.Gray $Col.GrayBg; return }

    $svc = Get-Service usbipd -ErrorAction SilentlyContinue
    if ($svc -and $svc.Status -eq 'Running') { Set-Pill $pillSvc '● 服務執行中' $Col.Green $Col.GreenBg }
    else { Set-Pill $pillSvc '● 服務未執行' $Col.Amber $Col.AmberBg }

    Render-Addresses
    $Script:Suppress = $true
    $hv = Test-HyperVPresent
    $chkHyperV.Enabled = $hv
    $chkHyperV.Text = if ($hv) { 'Hyper-V 虛擬機' } else { 'Hyper-V 虛擬機（未啟用 Hyper-V）' }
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
            if (-not (Ask-YesNo "強制分享 $Bus？`r`n`r`n這台電腦本身會暫時不能用這個裝置，有些裝置要重開機才生效。`r`n不要強制分享正在用的鍵盤或滑鼠！")) { return }
            $args2 = @('bind', '--busid', $Bus, '--force')
        }
    }
    $r = Use-Busy $form { Invoke-Native $exe $args2 30 }
    if ($r.Code -ne 0) {
        $hint = if ($Op -eq 'bind') { "`r`n`r`n裝置可能被這台電腦的程式佔用，可以改用「⋯ → 強制分享」。" } else { '' }
        Show-Msg ("操作失敗：`r`n`r`n" + $r.Out + $hint) 'Error'
    }
    Use-Busy $form { Refresh-All }
}

# ---------- 事件 ----------
$btnRefresh.Add_Click({ Use-Busy $form { Refresh-All } })
$btnCopy.Add_Click({ [System.Windows.Forms.Clipboard]::SetText($env:COMPUTERNAME); $btnCopy.Text = '已複製' })

$chkHyperV.Add_CheckedChanged({
    if ($Script:Suppress) { return }
    if ($chkHyperV.Checked) {
        Enable-HyperVFirewall
        if (-not (Get-NetFirewallRule -DisplayName $FwRuleNameVM -ErrorAction SilentlyContinue)) {
            Show-Msg "找不到 Hyper-V 內部虛擬交換器。`r`n虛擬機如果用「外部交換器」，就跟一般區網電腦一樣，不需要這個設定。" 'Warning'
        }
    } else { Remove-NetFirewallRule -DisplayName $FwRuleNameVM -ErrorAction SilentlyContinue }
    Use-Busy $form { Refresh-All }
})

function Invoke-Install {
    $argStr = ''
    if ((Test-HyperVPresent) -and (Ask-YesNo "偵測到 Hyper-V。`r`n要允許 Hyper-V 虛擬機連到這台電腦嗎？")) { $argStr += ' -AllowHyperV' }
    $pub = @(Get-NetConnectionProfile -ErrorAction SilentlyContinue | Where-Object { $_.NetworkCategory -eq 'Public' })
    if ($pub.Count) {
        $names = ($pub | ForEach-Object { "  - $($_.Name)" }) -join "`r`n"
        if (Ask-YesNo "下列網路目前是「公用」，其他電腦會被防火牆擋住：`r`n$names`r`n`r`n要改成「私人」嗎？（只在家裡或信任的網路才建議改）") { $argStr += ' -SetPrivate' }
    }
    $script = Join-Path $PSScriptRoot 'Install-Server.ps1'
    $code = Start-AndWait $form 'powershell.exe' "-NoProfile -ExecutionPolicy Bypass -File `"$script`"$argStr"
    Use-Busy $form { Refresh-All }
    if ($code -eq 0) { Show-Msg '安裝完成！在清單裡按「分享」，就能把 USB 分享出去。' }
}
$btnInstall.Add_Click({ Invoke-Install })
$miRepair.Add_Click({ Invoke-Install })
$miRestart.Add_Click({ Use-Busy $form { Restart-Service usbipd -ErrorAction SilentlyContinue; Refresh-All } })
$miCheck.Add_Click({ Invoke-UpdateCheck })
$miGitHub.Add_Click({ Open-ProjectPage })
$miAbout.Add_Click({ Show-About '伺服器端' })
$miRemove.Add_Click({
    if (-not (Ask-YesNo '確定要解除安裝 usbipd-win，並移除防火牆規則嗎？')) { return }
    $exe = Get-UsbipdExe
    if ($exe) { [void](Use-Busy $form { Invoke-Native $exe @('unbind', '--all') 30 }) }
    Remove-NetFirewallRule -DisplayName $FwRuleName -ErrorAction SilentlyContinue
    Remove-NetFirewallRule -DisplayName $FwRuleNameVM -ErrorAction SilentlyContinue
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        [void](Start-AndWait $form 'winget.exe' 'uninstall --id dorssel.usbipd-win -e --silent')
    }
    if (Get-UsbipdExe) { Show-Msg '請在接下來開啟的「程式和功能」視窗，手動移除 usbipd-win。'; Start-Process appwiz.cpl }
    else { Show-Msg '已解除安裝。' }
    Use-Busy $form { Refresh-All }
})

Initialize-UpdateUi $form $btnUpdate 'Easy2USB-Server.bat'
$form.Add_Shown({ Use-Busy $form { Refresh-All } })
try { [void]$form.ShowDialog() }
catch { Show-Msg ("發生錯誤：`r`n" + $_.Exception.Message) 'Error' }
