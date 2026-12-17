# Easy2USB 圖形介面共用：配色、字型、元件、更新檢查
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

function C([string]$Hex) { return [System.Drawing.ColorTranslator]::FromHtml($Hex) }

$Script:Col = @{
    Bg = C '#EEF1F5'; Card = C '#FFFFFF'; Border = C '#E2E7EE'; Line = C '#EEF1F4'; Soft = C '#F3F6FA'; Footer = C '#FAFBFC'
    Text = C '#1B2430'; Muted = C '#5B6675'; BtnBorder = C '#CDD4DE'
    Accent = C '#2563EB'; AccentHover = C '#1D4ED8'
    GreenBg = C '#E3F3EA'; Green = C '#17663F'
    BlueBg = C '#E1EAFE'; Blue = C '#1D4ED8'; RowHi = C '#F5F8FF'
    GrayBg = C '#EEF1F5'; Gray = C '#4A5565'
    AmberBg = C '#FFF1DC'; Amber = C '#8A4B00'
    RedBg = C '#FDECEA'; Red = C '#B42318'
    PurpleBg = C '#EDE9FE'; Purple = C '#5B21B6'
}

$UiFace = if ($Lang -eq 'zh-TW') { 'Microsoft JhengHei UI' } else { 'Segoe UI' }
$Script:F = @{
    Body  = New-Object System.Drawing.Font($UiFace, 10)
    Small = New-Object System.Drawing.Font($UiFace, 9)
    Bold  = New-Object System.Drawing.Font($UiFace, 10, [System.Drawing.FontStyle]::Bold)
    H2    = New-Object System.Drawing.Font($UiFace, 12, [System.Drawing.FontStyle]::Bold)
    H1    = New-Object System.Drawing.Font($UiFace, 16, [System.Drawing.FontStyle]::Bold)
    Mono  = New-Object System.Drawing.Font('Consolas', 11)
    MonoS = New-Object System.Drawing.Font('Consolas', 9.5)
    Icon  = New-Object System.Drawing.Font('Segoe MDL2 Assets', 13)
    IconS = New-Object System.Drawing.Font('Segoe MDL2 Assets', 11)
}

function New-MainForm([string]$Title, [int]$W, [int]$H) {
    $f = New-Object System.Windows.Forms.Form
    $f.Text = $Title
    $f.ClientSize = New-Object System.Drawing.Size($W, $H)
    $f.StartPosition = 'CenterScreen'
    $f.Font = $F.Body
    $f.BackColor = $Col.Bg
    $f.ForeColor = $Col.Text
    $f.FormBorderStyle = 'FixedSingle'
    $f.MaximizeBox = $false
    return $f
}

function Add-Ctl($Parent, [string]$Type, [int]$X, [int]$Y, [int]$W, [int]$H, [hashtable]$Props = @{}) {
    $c = New-Object "System.Windows.Forms.$Type"
    $c.Location = New-Object System.Drawing.Point($X, $Y)
    $c.Size = New-Object System.Drawing.Size($W, $H)
    foreach ($k in $Props.Keys) { $c.$k = $Props[$k] }
    $Parent.Controls.Add($c)
    return $c
}

# 白色卡片（1px 邊框）
function New-Card($Parent, [int]$X, [int]$Y, [int]$W, [int]$H, $Back = $null) {
    if (-not $Back) { $Back = $Col.Card }
    $p = Add-Ctl $Parent 'Panel' $X $Y $W $H @{ BackColor = $Back }
    $p.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($Col.Border)
        $e.Graphics.DrawRectangle($pen, 0, 0, $s.Width - 1, $s.Height - 1)
        $pen.Dispose()
    })
    return $p
}

function New-Lbl($Parent, [string]$Text, [int]$X, [int]$Y, [int]$W, [int]$H, $Font = $null, $Fore = $null, [string]$Align = 'MiddleLeft') {
    if (-not $Font) { $Font = $F.Body }
    if (-not $Fore) { $Fore = $Col.Text }
    return (Add-Ctl $Parent 'Label' $X $Y $W $H @{ Text = $Text; Font = $Font; ForeColor = $Fore; TextAlign = $Align; AutoEllipsis = $true; BackColor = [System.Drawing.Color]::Transparent })
}

# Primary = 藍底白字；否則白底灰框
function New-Btn($Parent, [string]$Text, [int]$X, [int]$Y, [int]$W, [int]$H, [switch]$Primary, $Font = $null) {
    $b = Add-Ctl $Parent 'Button' $X $Y $W $H @{ Text = $Text; FlatStyle = 'Flat'; Cursor = [System.Windows.Forms.Cursors]::Hand; UseVisualStyleBackColor = $false }
    if ($Font) { $b.Font = $Font }
    if ($Primary) {
        $b.BackColor = $Col.Accent; $b.ForeColor = [System.Drawing.Color]::White
        $b.FlatAppearance.BorderSize = 0
        $b.FlatAppearance.MouseOverBackColor = $Col.AccentHover
    } else {
        $b.BackColor = $Col.Card; $b.ForeColor = $Col.Text
        $b.FlatAppearance.BorderColor = $Col.BtnBorder
        $b.FlatAppearance.MouseOverBackColor = $Col.Soft
    }
    return $b
}

# 狀態標籤（自動寬度）
function New-Pill($Parent, [string]$Text, [int]$X, [int]$Y, $Fore, $Back, $Font = $null) {
    if (-not $Font) { $Font = $F.Small }
    $l = Add-Ctl $Parent 'Label' $X $Y 10 10 @{ Text = $Text; Font = $Font; ForeColor = $Fore; BackColor = $Back; AutoSize = $true; Padding = (New-Object System.Windows.Forms.Padding(8, 3, 8, 3)) }
    return $l
}
function Set-Pill($Pill, [string]$Text, $Fore, $Back) { $Pill.Text = $Text; $Pill.ForeColor = $Fore; $Pill.BackColor = $Back }

# 裝置名稱 → Segoe MDL2 圖示
function Get-DeviceGlyph([string]$Desc) {
    $d = "$Desc"
    if ($d -match '序列|Serial|COM\d|CH340|CP210|FTDI|Arduino') { return [string][char]0xE756 }
    if ($d -match '鍵盤|Keyboard') { return [string][char]0xE765 }
    if ($d -match '滑鼠|Mouse') { return [string][char]0xE962 }
    if ($d -match '輸入|Input|HID|手把|Gamepad|Controller.*Game|Xbox') { return [string][char]0xE7FC }
    if ($d -match 'Audio|音訊|Headset|耳機|Speaker|喇叭') { return [string][char]0xE7F6 }
    if ($d -match 'Bluetooth|藍牙') { return [string][char]0xE702 }
    if ($d -match 'Ethernet|GbE|FE Family|LAN|網路|Network|Wi-?Fi|Wireless LAN') { return [string][char]0xE839 }
    if ($d -match 'Camera|Webcam|相機|攝影') { return [string][char]0xE722 }
    if ($d -match 'Storage|大容量|Mass|Disk|磁碟|Flash') { return [string][char]0xEDA2 }
    if ($d -match 'Printer|印表機') { return [string][char]0xE749 }
    if ($d -match 'LED|AURA|RGB|Light') { return [string][char]0xE781 }
    return [string][char]0xE88E
}

function New-IconBox($Parent, [string]$Glyph, [int]$X, [int]$Y, $Fore, $Back) {
    return (Add-Ctl $Parent 'Label' $X $Y 36 36 @{ Text = $Glyph; Font = $F.Icon; ForeColor = $Fore; BackColor = $Back; TextAlign = 'MiddleCenter' })
}

# 底線（清單每列之間）
function Add-BottomLine($Panel) {
    $Panel.Add_Paint({
        param($s, $e)
        $pen = New-Object System.Drawing.Pen($Col.Line)
        $e.Graphics.DrawLine($pen, 0, $s.Height - 1, $s.Width, $s.Height - 1)
        $pen.Dispose()
    })
}

function Clear-Children($Container) {
    $old = @($Container.Controls)
    $Container.Controls.Clear()
    foreach ($c in $old) { $c.Dispose() }
}

function Show-Msg([string]$Text, [string]$Icon = 'Information') {
    [void][System.Windows.Forms.MessageBox]::Show($Text, 'Easy2USB', 'OK', $Icon)
}
function Ask-YesNo([string]$Text) {
    return ([System.Windows.Forms.MessageBox]::Show($Text, 'Easy2USB', 'YesNo', 'Question') -eq 'Yes')
}

# 執行外部程式（有進度視窗），等待期間介面照常重繪
function Start-AndWait($Form, [string]$File, [string]$Arguments) {
    $Form.Enabled = $false
    try {
        $p = Start-Process -FilePath $File -ArgumentList $Arguments -PassThru
        while (-not $p.HasExited) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 120 }
        return $p.ExitCode
    } finally { $Form.Enabled = $true }
}

# 忙碌中：停用視窗避免重複點擊（可巢狀）
$Script:BusyDepth = 0
function Use-Busy($Form, [scriptblock]$Action) {
    $Script:BusyDepth++
    if ($Script:BusyDepth -eq 1) { $Form.UseWaitCursor = $true; $Form.Enabled = $false; [System.Windows.Forms.Application]::DoEvents() }
    try { & $Action }
    finally {
        $Script:BusyDepth--
        if ($Script:BusyDepth -le 0) { $Script:BusyDepth = 0; $Form.Enabled = $true; $Form.UseWaitCursor = $false }
    }
}

# ---------- 更新 ----------
# 標題列旁的「有新版本」按鈕；背景檢查，不會卡住畫面
function Initialize-UpdateUi($Form, $Badge, [string]$RelaunchBat) {
    $Script:UpdForm = $Form; $Script:UpdBadge = $Badge; $Script:UpdBat = $RelaunchBat; $Script:UpdInfo = $null
    $Badge.Visible = $false
    $Badge.Add_Click({ Invoke-UpdateNow })
    if (-not (Test-UpdateConfigured)) { return }
    $Script:UpdPs = [PowerShell]::Create()
    [void]$Script:UpdPs.AddScript($ReleaseQuery.ToString()).AddArgument($AppRepoOwner).AddArgument($AppRepoName)
    $Script:UpdHandle = $Script:UpdPs.BeginInvoke()
    $Script:UpdTimer = New-Object System.Windows.Forms.Timer
    $Script:UpdTimer.Interval = 400
    $Script:UpdTimer.Add_Tick({
        if (-not $Script:UpdHandle.IsCompleted) { return }
        $Script:UpdTimer.Stop()
        $r = @($Script:UpdPs.EndInvoke($Script:UpdHandle)) | Select-Object -First 1
        $Script:UpdPs.Dispose()
        if ($r -and $r.Ok -and (Test-NewerVersion $r.Version $AppVersion)) { Show-UpdateBadge $r }
    })
    $Script:UpdTimer.Start()
}

function Show-UpdateBadge($Info) {
    $Script:UpdInfo = $Info
    $Script:UpdBadge.Text = T 'g.upd.badge' $Info.Version
    $Script:UpdBadge.Width = [System.Windows.Forms.TextRenderer]::MeasureText($Script:UpdBadge.Text, $Script:UpdBadge.Font).Width + 28
    $Script:UpdBadge.Left = $Script:UpdBadge.Tag - $Script:UpdBadge.Width
    $Script:UpdBadge.Visible = $true
}

function Invoke-UpdateNow {
    $i = $Script:UpdInfo
    if (-not $i) { return }
    $notes = if ($i.Notes) { (T 'g.upd.notes') + ($i.Notes.Substring(0, [Math]::Min(600, $i.Notes.Length))) } else { '' }
    if (-not (Ask-YesNo (T 'g.upd.confirm' $AppVersion $i.Version $notes))) { return }
    try {
        Use-Busy $Script:UpdForm { Start-AppUpdate $i $Script:UpdBat }
        $Script:UpdForm.Close()
    } catch { Show-Msg (T 'g.upd.failed' $_.Exception.Message) 'Error' }
}

# 手動檢查（設定選單）
function Invoke-UpdateCheck {
    if (-not (Test-UpdateConfigured)) { Show-Msg (T 'g.upd.noConfig'); return }
    $r = Use-Busy $Script:UpdForm { & $ReleaseQuery $AppRepoOwner $AppRepoName }
    if (-not $r -or -not $r.Ok) {
        $why = if ($r -and $r.Error -eq 'NOZIP') { T 'upd.noZip' } elseif ($r) { $r.Error } else { '' }
        Show-Msg (T 'g.upd.checkFail' $why) 'Warning'; return
    }
    if (Test-NewerVersion $r.Version $AppVersion) { Show-UpdateBadge $r; Invoke-UpdateNow }
    else { Show-Msg (T 'g.upd.latest' $AppVersion) }
}

function Open-ProjectPage { if (Test-UpdateConfigured) { Start-Process $AppRepoUrl } else { Show-Msg (T 'g.noRepo') } }

function Show-About([string]$Side) {
    $repo = if (Test-UpdateConfigured) { $AppRepoUrl } else { T 'g.notSet' }
    Show-Msg (T 'g.about' $Side $AppVersion $repo)
}

# 「語言 / Language」子選單：跟隨系統／正體中文／English，選了就重新開啟程式
function Add-LanguageMenu($Menu, $Form, [string]$RelaunchBat) {
    $root = New-Object System.Windows.Forms.ToolStripMenuItem (T 'g.menu.lang')
    $cur = Get-LangSetting
    $sysName = T ('g.lang.' + (Get-SystemLang))
    foreach ($opt in @(@('auto', (T 'g.lang.auto' $sysName)), @('zh-TW', (T 'g.lang.zh-TW')), @('en', (T 'g.lang.en')))) {
        $it = New-Object System.Windows.Forms.ToolStripMenuItem $opt[1]
        $it.Tag = $opt[0]
        $it.Checked = ($cur -eq $opt[0])
        $it.Add_Click({
            param($s, $e)
            if ($s.Tag -eq (Get-LangSetting)) { return }
            $before = $Lang
            Set-LangSetting $s.Tag
            if ((Resolve-Lang $s.Tag) -eq $before) { foreach ($x in $s.Owner.Items) { $x.Checked = ($x.Tag -eq $s.Tag) }; return }
            Start-Process -FilePath (Join-Path $AppRoot $Script:LangBat) -WorkingDirectory $AppRoot
            $Script:LangForm.Close()
        })
        [void]$root.DropDownItems.Add($it)
    }
    $Script:LangBat = $RelaunchBat; $Script:LangForm = $Form
    [void]$Menu.Items.Add($root)
}
