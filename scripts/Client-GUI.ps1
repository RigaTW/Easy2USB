# Easy2USB 使用者端（使用其他電腦分享的 USB）
. "$PSScriptRoot\Common.ps1"
. "$PSScriptRoot\Updater.ps1"
. "$PSScriptRoot\GuiCommon.ps1"

if (-not (Test-IsAdmin)) { Show-Msg '請用系統管理員身分執行（雙擊 Easy2USB-Client.bat 會自動要求）' 'Warning'; exit 1 }
Get-ChildItem -Path $AppRoot -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

$W = 1040; $H = 664
$form = New-MainForm "Easy2USB 使用者端  v$AppVersion" $W $H
$Script:Suppress = $false
$Script:Connected = $false

# ---------- 標題列 ----------
[void](New-Lbl $form '使用遠端的 USB' 24 18 260 36 $F.H1)
$btnMenu = New-Btn $form ([string][char]0xE700) ($W - 24 - 40) 20 40 36 -Font $F.IconS
$boxAuto = Add-Ctl $form 'Panel' ($W - 24 - 40 - 10 - 250) 20 250 36 @{ BackColor = $Col.Card; BorderStyle = 'FixedSingle' }
$chkAuto = Add-Ctl $boxAuto 'CheckBox' 12 4 232 26 @{ Text = '登入 Windows 時自動連接'; BackColor = $Col.Card }
$btnUpdate = New-Btn $form '' 0 20 10 36
$btnUpdate.BackColor = $Col.AmberBg; $btnUpdate.ForeColor = $Col.Amber; $btnUpdate.FlatAppearance.BorderSize = 0
$btnUpdate.FlatAppearance.MouseOverBackColor = C '#FFE6BF'; $btnUpdate.Font = $F.Bold
$btnUpdate.Tag = $boxAuto.Left - 10

$menu = New-Object System.Windows.Forms.ContextMenuStrip
$miRepair = $menu.Items.Add('重新安裝／修復')
$miForget = $menu.Items.Add('清除記住的裝置')
[void]$menu.Items.Add('-')
$miCheck  = $menu.Items.Add('檢查更新')
$miGitHub = $menu.Items.Add('GitHub 專案頁')
$miAbout  = $menu.Items.Add('關於 Easy2USB')
[void]$menu.Items.Add('-')
$miRemove = $menu.Items.Add('解除安裝 usbip-win2')
$btnMenu.Add_Click({ $menu.Show($btnMenu, 0, $btnMenu.Height) })

# ---------- 尚未安裝 ----------
$pnlSetup = New-Card $form 24 72 ($W - 48) ($H - 96)
[void](New-Lbl $pnlSetup '還沒安裝使用者端元件' 0 150 ($W - 48) 40 $F.H1 $null 'MiddleCenter')
[void](New-Lbl $pnlSetup "按下安裝後會自動下載 usbip-win2（開源、免費），並安裝虛擬 USB 驅動。`r`n大約一分鐘，需要網路；裝完如果連接失敗，請重新開機一次。" 0 196 ($W - 48) 50 $F.Body $Col.Muted 'MiddleCenter')
$btnInstall = New-Btn $pnlSetup '安裝' ([int](($W - 48 - 200) / 2)) 270 200 48 -Primary -Font $F.H2

# ---------- 伺服器列 ----------
$cardSrv = New-Card $form 24 72 ($W - 48) 68
[void](New-Lbl $cardSrv '伺服器' 18 0 60 68 $F.Bold)
$txtServer = Add-Ctl $cardSrv 'TextBox' 84 19 560 30 @{ Font = $F.Mono; BorderStyle = 'FixedSingle' }
$btnConnect = New-Btn $cardSrv '連線' 656 15 96 38 -Primary -Font $F.Bold
$pillConn = New-Pill $cardSrv '未設定' 768 23 $Col.Gray $Col.GrayBg
$lblSrvHint = New-Lbl $cardSrv '' 768 46 200 18 $F.Small $Col.Muted

# ---------- 左：伺服器分享的裝置 ----------
$cardRemote = New-Card $form 24 156 556 ($H - 156 - 24)
$rw = $cardRemote.Width
[void](New-Lbl $cardRemote '伺服器分享的裝置' 18 14 170 28 $F.H2)
$lblRemoteN = New-Lbl $cardRemote '' 190 14 200 28 $F.Small $Col.Muted
$btnList = New-Btn $cardRemote ([string][char]0xE72C) ($rw - 18 - 36) 12 36 34 -Font $F.IconS
[void](Add-Ctl $cardRemote 'Panel' 1 56 ($rw - 2) 1 @{ BackColor = $Col.Line })
$flowRemote = Add-Ctl $cardRemote 'FlowLayoutPanel' 1 57 ($rw - 2) ($cardRemote.Height - 57 - 40) @{ FlowDirection = 'TopDown'; WrapContents = $false; AutoScroll = $true; BackColor = $Col.Card }
$footR = Add-Ctl $cardRemote 'Panel' 1 ($cardRemote.Height - 40) ($rw - 2) 39 @{ BackColor = $Col.Footer }
[void](New-Lbl $footR '看不到裝置？先到伺服器端按「分享」，再按右上角的重新整理。' 17 0 ($rw - 40) 39 $F.Small $Col.Muted)

# ---------- 右：這台正在用 ----------
$cardMine = New-Card $form 596 156 420 ($H - 156 - 24)
$mw = $cardMine.Width; $mh = $cardMine.Height
[void](New-Lbl $cardMine '這台電腦正在用' 18 14 160 28 $F.H2)
$lblMineN = New-Lbl $cardMine '' 180 14 100 28 $F.Small $Col.Muted
[void](Add-Ctl $cardMine 'Panel' 1 56 ($mw - 2) 1 @{ BackColor = $Col.Line })
$flowMine = Add-Ctl $cardMine 'FlowLayoutPanel' 1 57 ($mw - 2) ($mh - 57 - 150) @{ FlowDirection = 'TopDown'; WrapContents = $false; AutoScroll = $true; BackColor = $Col.Card }
[void](Add-Ctl $cardMine 'Panel' 1 ($mh - 150) ($mw - 2) 1 @{ BackColor = $Col.Line })
$lblRemember = New-Lbl $cardMine '' 18 ($mh - 140) ($mw - 36) 24 $F.Small $Col.Muted
$btnReconnect = New-Btn $cardMine '一鍵連接記住的裝置' 18 ($mh - 110) ($mw - 36) 46 -Primary -Font $F.H2
$btnDetachAll = New-Btn $cardMine '全部中斷' 18 ($mh - 56) ($mw - 36) 38

# ---------- 列 ----------
function New-RemoteRow($d, [int]$RowW) {
    $row = New-Object System.Windows.Forms.Panel
    $row.Size = New-Object System.Drawing.Size($RowW, 62); $row.Margin = New-Object System.Windows.Forms.Padding(0); $row.BackColor = $Col.Card
    Add-BottomLine $row
    [void](New-IconBox $row (Get-DeviceGlyph $d.Desc) 16 13 $Col.Gray $Col.GrayBg)
    $b = New-Btn $row '連接' ($RowW - 16 - 84) 14 84 34 -Primary
    $b.Tag = $d.BusId
    $b.Add_Click({ param($s, $e) Invoke-Attach $s.Tag })
    $nameW = $RowW - 16 - 84 - 12 - 64
    [void](New-Lbl $row $d.Desc 64 10 $nameW 22 $F.Bold)
    [void](New-Lbl $row "BUSID $($d.BusId)" 64 32 $nameW 20 $F.Small $Col.Muted)
    return $row
}

function New-MineRow($a, [int]$RowW, [bool]$Remembered) {
    $row = New-Object System.Windows.Forms.Panel
    $row.Size = New-Object System.Drawing.Size($RowW, 88); $row.Margin = New-Object System.Windows.Forms.Padding(0); $row.BackColor = $Col.RowHi
    Add-BottomLine $row
    [void](New-IconBox $row (Get-DeviceGlyph $a.Desc) 16 12 $Col.Blue $Col.BlueBg)
    $b = New-Btn $row '中斷' ($RowW - 16 - 72) 13 72 34
    $b.Tag = $a.Port
    $b.Add_Click({ param($s, $e) Invoke-Detach $s.Tag })
    $nameW = $RowW - 16 - 72 - 12 - 64
    $desc = if ($a.Desc) { $a.Desc } else { "Port $($a.Port)" }
    [void](New-Lbl $row $desc 64 8 $nameW 22 $F.Bold)
    $from = if ($a.Server) { "・來自 $($a.Server)" } else { '' }
    [void](New-Lbl $row "BUSID $($a.BusId)$from" 64 30 $nameW 20 $F.Small $Col.Muted)
    if ($a.BusId) {
        $c = Add-Ctl $row 'CheckBox' 64 54 ($RowW - 80) 26 @{ Text = '記住這個裝置，下次自動連接'; Checked = $Remembered; Font = $F.Small; ForeColor = $Col.Gray; BackColor = $Col.RowHi; Tag = $a.BusId }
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

# ---------- 畫面更新 ----------
function Refresh-Mine {
    $cfg = Load-ClientCfg
    $att = @(Get-Attached)
    $lblMineN.Text = "$($att.Count) 個"
    Fill-Flow $flowMine $att 88 { param($a, $w) New-MineRow $a $w ($cfg.Devices -contains $a.BusId) } '目前沒有連接任何裝置'
    $lblRemember.Text = '記住的裝置：' + $(if ($cfg.Devices.Count) { $cfg.Devices -join '、' } else { '（無）' })
    $btnReconnect.Enabled = [bool]$cfg.Devices.Count
    $btnDetachAll.Enabled = [bool]$att.Count
    return $att
}

function Refresh-Remote {
    $cfg = Load-ClientCfg
    $Script:Connected = $false
    if (-not $cfg.Server) {
        Set-Pill $pillConn '未設定' $Col.Gray $Col.GrayBg; $lblSrvHint.Text = '輸入電腦名稱或 IP'
        $lblRemoteN.Text = ''
        Fill-Flow $flowRemote @() 62 {} '先在上面輸入伺服器，按「連線」'
        return
    }
    if (-not (Test-Port $cfg.Server)) {
        Set-Pill $pillConn '● 連不到' $Col.Red $Col.RedBg; $lblSrvHint.Text = 'TCP 3240 沒有回應'
        $lblRemoteN.Text = ''
        Fill-Flow $flowRemote @() 62 {} "連不到 $($cfg.Server)`r`n確認伺服器端已安裝、兩台在同一個網路；`r`n虛擬機的話，伺服器端要勾選「Hyper-V 虛擬機」。"
        return
    }
    $Script:Connected = $true
    Set-Pill $pillConn '● 已連線' $Col.Green $Col.GreenBg; $lblSrvHint.Text = ''
    $list = @(Get-RemoteDevices $cfg.Server)
    $lblRemoteN.Text = "$($list.Count) 個可連接"
    Fill-Flow $flowRemote $list 62 { param($d, $w) New-RemoteRow $d $w } "伺服器目前沒有分享可用的裝置`r`n（或都已經被其他電腦使用中）"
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

# ---------- 動作 ----------
function Set-Remembered([string]$Bus, [bool]$On) {
    $cfg = Load-ClientCfg
    if ($On) { $cfg.Devices = @(@($cfg.Devices) + $Bus | Select-Object -Unique) }
    else { $cfg.Devices = @($cfg.Devices | Where-Object { $_ -ne $Bus }) }
    Save-ClientCfg $cfg
    $lblRemember.Text = '記住的裝置：' + $(if ($cfg.Devices.Count) { $cfg.Devices -join '、' } else { '（無）' })
    $btnReconnect.Enabled = [bool]$cfg.Devices.Count
}

function Attach-One([string]$Bus) {
    $cfg = Load-ClientCfg
    $r = Invoke-Native (Get-UsbipExe) @('attach', '-r', $cfg.Server, '-b', $Bus) 30
    if ($r.Code -eq 0) { Set-Remembered $Bus $true; return $null }
    return "$Bus：$($r.Out)"
}

function Invoke-Attach([string]$Bus) {
    $err = Use-Busy $form { Attach-One $Bus }
    Use-Busy $form { Refresh-All }
    if ($err) { Show-Msg ("連接失敗：`r`n`r`n$err`r`n`r`n剛安裝完的話，請先重新開機再試。") 'Error' }
}

function Invoke-Detach([string]$Port) {
    Use-Busy $form { [void](Invoke-Native (Get-UsbipExe) @('detach', '-p', $Port) 15); Refresh-All }
}

$btnConnect.Add_Click({
    $h = $txtServer.Text.Trim()
    if (-not $h) { Show-Msg '請輸入伺服器的電腦名稱或 IP'; return }
    $cfg = Load-ClientCfg
    if ($cfg.Server -ne $h) { $cfg.Server = $h; Save-ClientCfg $cfg }
    Use-Busy $form { Refresh-Remote }
})
$txtServer.Add_KeyDown({ param($s, $e) if ($e.KeyCode -eq 'Enter') { $e.SuppressKeyPress = $true; $btnConnect.PerformClick() } })
$btnList.Add_Click({ Use-Busy $form { Refresh-All } })

$btnReconnect.Add_Click({
    $cfg = Load-ClientCfg
    if (-not (Test-Port $cfg.Server)) { Show-Msg "連不到伺服器 $($cfg.Server)" 'Warning'; return }
    $errs = Use-Busy $form {
        $have = @(Get-Attached | ForEach-Object { $_.BusId })
        foreach ($b in $cfg.Devices) { if ($have -notcontains $b) { Attach-One $b } }
    }
    Use-Busy $form { Refresh-All }
    $errs = @($errs | Where-Object { $_ })
    if ($errs.Count) { Show-Msg ("部分裝置連接失敗：`r`n`r`n" + ($errs -join "`r`n")) 'Warning' }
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
        } catch { Show-Msg ("設定失敗：" + $_.Exception.Message) 'Error' }
    } else { Unregister-ScheduledTask -TaskName $AutoTaskName -Confirm:$false -ErrorAction SilentlyContinue }
    $Script:Suppress = $true
    $chkAuto.Checked = [bool](Get-ScheduledTask -TaskName $AutoTaskName -ErrorAction SilentlyContinue)
    $Script:Suppress = $false
})

function Invoke-Install {
    $script = Join-Path $PSScriptRoot 'Install-Client.ps1'
    $code = Start-AndWait $form 'powershell.exe' "-NoProfile -ExecutionPolicy Bypass -File `"$script`""
    Use-Busy $form { Refresh-All }
    if ($code -eq 0) { Show-Msg "安裝完成！輸入伺服器的電腦名稱或 IP，按「連線」。`r`n如果之後連接失敗，請先重新開機。" }
}
$btnInstall.Add_Click({ Invoke-Install })
$miRepair.Add_Click({ Invoke-Install })
$miForget.Add_Click({ $cfg = Load-ClientCfg; $cfg.Devices = @(); Save-ClientCfg $cfg; Use-Busy $form { Refresh-All } })
$miCheck.Add_Click({ Invoke-UpdateCheck })
$miGitHub.Add_Click({ Open-ProjectPage })
$miAbout.Add_Click({ Show-About '使用者端' })
$miRemove.Add_Click({
    if (-not (Ask-YesNo '確定要解除安裝 usbip-win2 嗎？')) { return }
    Use-Busy $form { foreach ($a in (Get-Attached)) { [void](Invoke-Native (Get-UsbipExe) @('detach', '-p', $a.Port) 15) } }
    Unregister-ScheduledTask -TaskName $AutoTaskName -Confirm:$false -ErrorAction SilentlyContinue
    if (Get-Command winget -ErrorAction SilentlyContinue) {
        [void](Start-AndWait $form 'winget.exe' 'uninstall --id vadimgrn.usbip-win2 -e --silent')
    }
    if (Get-UsbipExe) { Show-Msg '請在接下來開啟的「程式和功能」視窗，手動移除 USBip。'; Start-Process appwiz.cpl }
    else { Show-Msg '已解除安裝，建議重新開機。' }
    Use-Busy $form { Refresh-All }
})

Initialize-UpdateUi $form $btnUpdate 'Easy2USB-Client.bat'
$form.Add_Shown({ Use-Busy $form { Refresh-All } })
try { [void]$form.ShowDialog() }
catch { Show-Msg ("發生錯誤：`r`n" + $_.Exception.Message) 'Error' }
