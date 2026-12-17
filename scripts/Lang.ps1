# Easy2USB 介面語言 / UI language
# 設定存在 %APPDATA%\Easy2USB\settings.json 的 Language：auto（跟隨系統）、zh-TW、en
# 新增語言：在 $Strings 加一組同樣 key 的表，並在 Resolve-Lang 與語言選單加上它

$Script:SettingsDir  = Join-Path $env:APPDATA 'Easy2USB'
$Script:SettingsFile = Join-Path $SettingsDir 'settings.json'
$Script:SupportedLangs = @('zh-TW', 'en')

function Get-LangSetting {
    try {
        $j = Get-Content $SettingsFile -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
        if (@('auto') + $SupportedLangs -contains [string]$j.Language) { return [string]$j.Language }
    } catch {}
    return 'auto'
}

function Set-LangSetting([string]$Value) {
    $data = @{}
    try {
        $j = Get-Content $SettingsFile -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json
        foreach ($p in $j.PSObject.Properties) { $data[$p.Name] = $p.Value }
    } catch {}
    $data['Language'] = $Value
    New-Item -ItemType Directory -Force -Path $SettingsDir | Out-Null
    [pscustomobject]$data | ConvertTo-Json | Set-Content -Path $SettingsFile -Encoding UTF8
}

# 中文系統（zh-TW、zh-HK、zh-CN…）用正體中文，其他語言用英文
function Get-SystemLang {
    $name = ''
    try { $name = (Get-UICulture).Name } catch {}
    if ($name -like 'zh*') { return 'zh-TW' }
    return 'en'
}

function Resolve-Lang([string]$Setting) {
    if ($SupportedLangs -contains $Setting) { return $Setting }
    return (Get-SystemLang)
}

$Script:Lang = Resolve-Lang (Get-LangSetting)

# T 'key' 參數1 參數2 … → 目前語言的文字（找不到時用英文，再找不到就顯示 key）
function T([string]$Key) {
    $s = $Strings[$Lang][$Key]
    if ($null -eq $s) { $s = $Strings['en'][$Key] }
    if ($null -eq $s) { return $Key }
    if ($args.Count) { return ($s -f $args) }
    return $s
}

$Script:Strings = @{
'en' = @{
    # ---------- common ----------
    'common.pressEnter'   = "Press Enter to continue"
    'common.timeout'      = "Timed out: no response for {0} seconds"
    'common.needAdmin'    = "Please run as administrator."
    'common.needAdminBat' = "Please run as administrator (double-click {0} and it will ask for permission)."
    'common.error'        = "Something went wrong:`r`n{0}"
    'common.noWinget'     = "winget is not available on this PC"
    'common.winget'       = "Installing {0} with winget ..."
    'common.downloading'  = "Downloading {0} ({1}) ..."
    'common.noAsset'      = "No matching installer found in {0}"
    'hv.noSwitch1'        = "No Hyper-V internal switch found (Hyper-V is off, or the VMs use an external switch)"
    'hv.noSwitch2'        = "A VM on an external switch is like any other PC on the LAN and doesn't need this"
    'hv.allowed'          = "VMs can now connect through: {0}"

    # ---------- installers ----------
    'is.title'        = "Easy2USB Server - Installing"
    'ic.title'        = "Easy2USB Client - Installing"
    'inst.only64'     = "Only 64-bit Windows is supported"
    'inst.already'    = "Already installed: {0}"
    'inst.wingetFail' = "winget didn't work, downloading from GitHub instead ..."
    'inst.dlFail'     = "Download or install failed: {0}"
    'inst.done'       = "Installed: {0}"
    'inst.exitCode'   = "Installer exit code {0}"
    'is.step1'        = "1/3 Installing usbipd-win"
    'is.manual'       = "Installation failed. Download the .msi from https://github.com/dorssel/usbipd-win/releases and install it manually."
    'is.step2'        = "2/3 Starting the usbipd service (starts with Windows)"
    'is.svcOk'        = "Service is running"
    'is.svcFail'      = "Couldn't start the service: {0} (a restart usually fixes this)"
    'is.step3'        = "3/3 Setting up the firewall"
    'is.fwOk'         = "LAN rule ready (same subnet only)"
    'is.private'      = "Changed public networks to private"
    'is.finished'     = "Server setup complete. This window will close."
    'ic.step1'        = "1/2 Checking the system"
    'ic.needBuild'    = "Windows 10 1903 (build 18362) or later is required; this PC is build {0}"
    'ic.sysOk'        = "Windows build {0}, {1}"
    'ic.step2'        = "2/2 Installing usbip-win2 (adds a virtual USB driver)"
    'ic.manual'       = "Installation failed. Download it from https://github.com/vadimgrn/usbip-win2/releases and install it manually."
    'ic.finished'     = "Client setup complete. This window will close."

    # ---------- shared UI ----------
    'g.side.server'   = "Server"
    'g.side.client'   = "Client"
    'g.install'       = "Install"
    'g.menu.lang'     = "語言 / Language"
    'g.lang.auto'     = "Follow system ({0})"
    'g.lang.zh-TW'    = "正體中文"
    'g.lang.en'       = "English"
    'g.menu.repair'   = "Reinstall / repair"
    'g.menu.check'    = "Check for updates"
    'g.menu.github'   = "GitHub project page"
    'g.menu.about'    = "About Easy2USB"
    'g.upd.badge'     = "v{0} available · Update"
    'g.upd.notes'     = "`r`n`r`nWhat's new:`r`n"
    'g.upd.confirm'   = "Update from v{0} to v{1}?`r`nThe app will close and reopen when the update is done. Your shares and settings are kept.{2}"
    'g.upd.failed'    = "Update failed:`r`n{0}"
    'g.upd.noConfig'  = "This build has no GitHub project set, so it can't check for updates."
    'g.upd.checkFail' = "Couldn't check for updates: {0}"
    'g.upd.latest'    = "You're on the latest version (v{0})."
    'g.noRepo'        = "The GitHub project address isn't set."
    'g.notSet'        = "(not set)"
    'g.about'         = "Easy2USB {0}`r`nVersion v{1}`r`n`r`nOpen source: {2}`r`nBuilt on usbipd-win and usbip-win2 (both open source)."
    'upd.noZip'       = "This release has no .zip package"
    'upd.shaFail'     = "The download failed verification (SHA256 mismatch). The update was cancelled."
    'upd.badPkg'      = "The update package is invalid (VERSION not found)."
    'upd.applyFail'   = "The update failed, so the previous version was restored.`r`nBackup: {0}"

    # ---------- server ----------
    's.window'        = "Easy2USB Server  v{0}"
    's.title'         = "Share this PC's USB devices"
    's.checking'      = "Checking…"
    's.refresh'       = "Refresh"
    's.menu.restart'  = "Restart service"
    's.menu.remove'   = "Uninstall usbipd-win"
    's.setup.title'   = "Server components aren't installed yet"
    's.setup.body'    = "Install downloads usbipd-win (free, open source) and sets up the service and firewall.`r`nIt takes about a minute and needs internet access."
    's.addr.head'     = "Other PCs connect to"
    's.copy'          = "Copy"
    's.copied'        = "Copied"
    's.addr.note'     = "The PC name stays the same after a reboot, so it's best for VMs."
    's.tag.lan'       = "LAN"
    's.allow.head'    = "Who can connect"
    's.allow.lan'     = "Same local network"
    's.allow.default' = "Default"
    's.allow.hv'      = "Hyper-V VMs"
    's.allow.hvOff'   = "Hyper-V VMs (Hyper-V not enabled)"
    's.tip'           = "Tips`r`n• A device can be used by one PC at a time`r`n• Keep each USB in the same port so its BUSID stays the same`r`n• Don't share the keyboard or mouse you're using"
    's.devices'       = "USB devices"
    's.count'         = "{0} devices · {1} shared"
    's.f.all'         = "All"
    's.f.shared'      = "Shared"
    's.f.inuse'       = "In use"
    's.footer'        = "Force share is under ⋯ — use it when a device is busy on this PC and normal sharing fails."
    's.st.none'       = "Not shared"
    's.st.shared'     = "Shared · waiting"
    's.st.forced'     = "Force-shared · waiting"
    's.st.inuse'      = "In use"
    's.btn.share'     = "Share"
    's.btn.unshare'   = "Unshare"
    's.btn.disconnect'= "Disconnect"
    's.more.force'    = "Force share"
    's.more.copy'     = "Copy BUSID"
    's.empty.filter'  = "No devices in this view"
    's.empty.none'    = "No USB devices found"
    's.svc.on'        = "● Service running"
    's.svc.off'       = "● Service stopped"
    's.notInstalled'  = "Not installed"
    's.force.confirm' = "Force share {0}?`r`n`r`nThis PC can't use the device while it's shared, and some devices need a restart first.`r`nDon't force share the keyboard or mouse you're using!"
    's.opFailed'      = "That didn't work:`r`n`r`n{0}{1}"
    's.opFailed.hint' = "`r`n`r`nThe device may be busy on this PC. Try ⋯ → Force share."
    's.hv.none'       = "No Hyper-V internal switch found.`r`nA VM on an external switch is like any other PC on the LAN and doesn't need this."
    's.ask.hv'        = "Hyper-V detected.`r`nAllow Hyper-V VMs to connect to this PC?"
    's.ask.private'   = "These networks are set to Public, so the firewall will block other PCs:`r`n{0}`r`n`r`nChange them to Private? (Only do this on your home network or another network you trust.)"
    's.installed'     = "Installed! Click Share next to a device to share it."
    's.remove.confirm'= "Uninstall usbipd-win and remove the firewall rules?"
    's.remove.manual' = "Please remove usbipd-win in the Programs and Features window that opens next."
    's.removed'       = "Uninstalled."

    # ---------- client ----------
    'c.window'        = "Easy2USB Client  v{0}"
    'c.title'         = "Use remote USB devices"
    'c.auto'          = "Auto-connect at Windows sign-in"
    'c.menu.forget'   = "Forget remembered devices"
    'c.menu.remove'   = "Uninstall usbip-win2"
    'c.setup.title'   = "Client components aren't installed yet"
    'c.setup.body'    = "Install downloads usbip-win2 (free, open source) and adds a virtual USB driver.`r`nIt takes about a minute and needs internet access. If attaching fails afterwards, restart once."
    'c.server'        = "Server"
    'c.connect'       = "Connect"
    'c.conn.unset'    = "Not set"
    'c.conn.down'     = "● Can't connect"
    'c.conn.up'       = "● Connected"
    'c.hint.enter'    = "Enter a PC name or IP"
    'c.hint.noReply'  = "No reply on TCP 3240"
    'c.remote.head'   = "Shared by the server"
    'c.remote.count'  = "{0} available"
    'c.remote.footer' = "Don't see a device? Click Share on the server, then refresh (top right)."
    'c.mine.head'     = "In use on this PC"
    'c.mine.count'    = "{0} attached"
    'c.reconnect'     = "Attach all remembered"
    'c.detachAll'     = "Disconnect all"
    'c.attach'        = "Attach"
    'c.detach'        = "Disconnect"
    'c.port'          = "Port {0}"
    'c.from'          = " · from {0}"
    'c.remember'      = "Remember and auto-connect next time"
    'c.empty.mine'    = "No devices attached"
    'c.empty.unset'   = "Enter the server above and click Connect"
    'c.empty.down'    = "Can't reach {0}`r`nCheck that the server is installed and both PCs are on the same network.`r`nFor a VM, tick 'Hyper-V VMs' on the server."
    'c.empty.none'    = "The server isn't sharing any available devices`r`n(or they're all in use by other PCs)"
    'c.remembered'    = "Remembered: {0}"
    'c.none'          = "(none)"
    'c.sep'           = ", "
    'c.needServer'    = "Enter the server's PC name or IP"
    'c.attachFailed'  = "Couldn't attach:`r`n`r`n{0}`r`n`r`nIf you just installed the client, restart and try again."
    'c.cantReach'     = "Can't reach server {0}"
    'c.someFailed'    = "Some devices couldn't be attached:`r`n`r`n{0}"
    'c.autoFailed'    = "Couldn't set this up: {0}"
    'c.installed'     = "Installed! Enter the server's PC name or IP and click Connect.`r`nIf attaching fails later, restart once."
    'c.remove.confirm'= "Uninstall usbip-win2?"
    'c.remove.manual' = "Please remove USBip in the Programs and Features window that opens next."
    'c.removed'       = "Uninstalled. A restart is recommended."
}
'zh-TW' = @{
    # ---------- 共用 ----------
    'common.pressEnter'   = "按 Enter 繼續"
    'common.timeout'      = "逾時：超過 {0} 秒沒有回應"
    'common.needAdmin'    = "請用系統管理員身分執行"
    'common.needAdminBat' = "請用系統管理員身分執行（雙擊 {0} 會自動要求）"
    'common.error'        = "發生錯誤：`r`n{0}"
    'common.noWinget'     = "這台電腦沒有 winget"
    'common.winget'       = "使用 winget 安裝 {0} ..."
    'common.downloading'  = "下載 {0} ({1}) ..."
    'common.noAsset'      = "在 {0} 找不到符合的安裝檔"
    'hv.noSwitch1'        = "找不到 Hyper-V 內部虛擬交換器（Hyper-V 沒開，或虛擬機都用外部交換器）"
    'hv.noSwitch2'        = "虛擬機如果用外部交換器，就跟一般區網電腦一樣，不需要這個設定"
    'hv.allowed'          = "已允許虛擬機從這些網卡連入：{0}"

    # ---------- 安裝 ----------
    'is.title'        = "Easy2USB 伺服器端 - 安裝中"
    'ic.title'        = "Easy2USB 使用者端 - 安裝中"
    'inst.only64'     = "只支援 64 位元 Windows"
    'inst.already'    = "已經安裝：{0}"
    'inst.wingetFail' = "winget 安裝沒有成功，改從 GitHub 下載 ..."
    'inst.dlFail'     = "下載或安裝失敗：{0}"
    'inst.done'       = "安裝完成：{0}"
    'inst.exitCode'   = "安裝程式結束代碼 {0}"
    'is.step1'        = "1/3 安裝 usbipd-win"
    'is.manual'       = "安裝失敗。請到 https://github.com/dorssel/usbipd-win/releases 手動下載 .msi 安裝。"
    'is.step2'        = "2/3 啟動 usbipd 服務（開機自動啟動）"
    'is.svcOk'        = "服務執行中"
    'is.svcFail'      = "服務啟動失敗：{0}（重開機後通常就會正常）"
    'is.step3'        = "3/3 設定防火牆"
    'is.fwOk'         = "區網連入規則已就緒（只允許同網段）"
    'is.private'      = "已把公用網路改成私人網路"
    'is.finished'     = "伺服器端安裝完成，這個視窗會自動關閉。"
    'ic.step1'        = "1/2 檢查系統"
    'ic.needBuild'    = "需要 Windows 10 1903（組建 18362）以上，目前是 {0}"
    'ic.sysOk'        = "Windows 組建 {0}，架構 {1}"
    'ic.step2'        = "2/2 安裝 usbip-win2（會安裝虛擬 USB 驅動）"
    'ic.manual'       = "安裝失敗。請到 https://github.com/vadimgrn/usbip-win2/releases 手動下載安裝。"
    'ic.finished'     = "使用者端安裝完成，這個視窗會自動關閉。"

    # ---------- 介面共用 ----------
    'g.side.server'   = "伺服器端"
    'g.side.client'   = "使用者端"
    'g.install'       = "安裝"
    'g.menu.lang'     = "語言 / Language"
    'g.lang.auto'     = "跟隨系統（{0}）"
    'g.lang.zh-TW'    = "正體中文"
    'g.lang.en'       = "English"
    'g.menu.repair'   = "重新安裝／修復"
    'g.menu.check'    = "檢查更新"
    'g.menu.github'   = "GitHub 專案頁"
    'g.menu.about'    = "關於 Easy2USB"
    'g.upd.badge'     = "有新版本 v{0}・立即更新"
    'g.upd.notes'     = "`r`n`r`n更新內容：`r`n"
    'g.upd.confirm'   = "要從 v{0} 更新到 v{1} 嗎？`r`n程式會關閉，更新完自動重新開啟。分享和連線設定都會保留。{2}"
    'g.upd.failed'    = "更新失敗：`r`n{0}"
    'g.upd.noConfig'  = "這個版本還沒設定 GitHub 專案位址，無法檢查更新。"
    'g.upd.checkFail' = "檢查更新失敗：{0}"
    'g.upd.latest'    = "目前已是最新版本（v{0}）。"
    'g.noRepo'        = "還沒設定 GitHub 專案位址。"
    'g.notSet'        = "（尚未設定）"
    'g.about'         = "Easy2USB {0}`r`n版本 v{1}`r`n`r`n開源專案：{2}`r`n使用 usbipd-win 與 usbip-win2（皆為開源專案）。"
    'upd.noZip'       = "這個版本沒有 .zip 安裝包"
    'upd.shaFail'     = "下載的檔案驗證失敗（SHA256 不符），已取消更新。"
    'upd.badPkg'      = "安裝包格式不正確（找不到 VERSION）。"
    'upd.applyFail'   = "更新失敗，已還原成原本的版本。`r`n備份在：{0}"

    # ---------- 伺服器端 ----------
    's.window'        = "Easy2USB 伺服器端  v{0}"
    's.title'         = "分享這台電腦的 USB"
    's.checking'      = "檢查中…"
    's.refresh'       = "重新整理"
    's.menu.restart'  = "重新啟動服務"
    's.menu.remove'   = "解除安裝 usbipd-win"
    's.setup.title'   = "還沒安裝伺服器元件"
    's.setup.body'    = "按下安裝後會自動下載 usbipd-win（開源、免費），並設定好服務和防火牆。`r`n大約一分鐘，需要網路。"
    's.addr.head'     = "其他電腦輸入這個連線"
    's.copy'          = "複製"
    's.copied'        = "已複製"
    's.addr.note'     = "電腦名稱重開機也不會變，虛擬機建議用這個。"
    's.tag.lan'       = "區網"
    's.allow.head'    = "允許誰連進來"
    's.allow.lan'     = "同一個區網"
    's.allow.default' = "預設"
    's.allow.hv'      = "Hyper-V 虛擬機"
    's.allow.hvOff'   = "Hyper-V 虛擬機（未啟用 Hyper-V）"
    's.tip'           = "小提醒`r`n• 同一個裝置同時間只能給一台用`r`n• USB 固定插同一個孔，BUSID 才不會變`r`n• 不要分享正在用的鍵盤或滑鼠"
    's.devices'       = "USB 裝置"
    's.count'         = "{0} 個・已分享 {1}"
    's.f.all'         = "全部"
    's.f.shared'      = "已分享"
    's.f.inuse'       = "使用中"
    's.footer'        = "「⋯」裡有強制分享：裝置被這台電腦的程式佔用、一般分享失敗時使用。"
    's.st.none'       = "未分享"
    's.st.shared'     = "已分享・等待連線"
    's.st.forced'     = "已強制分享・等待連線"
    's.st.inuse'      = "使用中"
    's.btn.share'     = "分享"
    's.btn.unshare'   = "取消分享"
    's.btn.disconnect'= "中斷"
    's.more.force'    = "強制分享"
    's.more.copy'     = "複製 BUSID"
    's.empty.filter'  = "這個分類目前沒有裝置"
    's.empty.none'    = "沒有偵測到 USB 裝置"
    's.svc.on'        = "● 服務執行中"
    's.svc.off'       = "● 服務未執行"
    's.notInstalled'  = "未安裝"
    's.force.confirm' = "強制分享 {0}？`r`n`r`n這台電腦本身會暫時不能用這個裝置，有些裝置要重開機才生效。`r`n不要強制分享正在用的鍵盤或滑鼠！"
    's.opFailed'      = "操作失敗：`r`n`r`n{0}{1}"
    's.opFailed.hint' = "`r`n`r`n裝置可能被這台電腦的程式佔用，可以改用「⋯ → 強制分享」。"
    's.hv.none'       = "找不到 Hyper-V 內部虛擬交換器。`r`n虛擬機如果用「外部交換器」，就跟一般區網電腦一樣，不需要這個設定。"
    's.ask.hv'        = "偵測到 Hyper-V。`r`n要允許 Hyper-V 虛擬機連到這台電腦嗎？"
    's.ask.private'   = "下列網路目前是「公用」，其他電腦會被防火牆擋住：`r`n{0}`r`n`r`n要改成「私人」嗎？（只在家裡或信任的網路才建議改）"
    's.installed'     = "安裝完成！在清單裡按「分享」，就能把 USB 分享出去。"
    's.remove.confirm'= "確定要解除安裝 usbipd-win，並移除防火牆規則嗎？"
    's.remove.manual' = "請在接下來開啟的「程式和功能」視窗，手動移除 usbipd-win。"
    's.removed'       = "已解除安裝。"

    # ---------- 使用者端 ----------
    'c.window'        = "Easy2USB 使用者端  v{0}"
    'c.title'         = "使用遠端的 USB"
    'c.auto'          = "登入 Windows 時自動連接"
    'c.menu.forget'   = "清除記住的裝置"
    'c.menu.remove'   = "解除安裝 usbip-win2"
    'c.setup.title'   = "還沒安裝使用者端元件"
    'c.setup.body'    = "按下安裝後會自動下載 usbip-win2（開源、免費），並安裝虛擬 USB 驅動。`r`n大約一分鐘，需要網路；裝完如果連接失敗，請重新開機一次。"
    'c.server'        = "伺服器"
    'c.connect'       = "連線"
    'c.conn.unset'    = "未設定"
    'c.conn.down'     = "● 連不到"
    'c.conn.up'       = "● 已連線"
    'c.hint.enter'    = "輸入電腦名稱或 IP"
    'c.hint.noReply'  = "TCP 3240 沒有回應"
    'c.remote.head'   = "伺服器分享的裝置"
    'c.remote.count'  = "{0} 個可連接"
    'c.remote.footer' = "看不到裝置？先到伺服器端按「分享」，再按右上角的重新整理。"
    'c.mine.head'     = "這台電腦正在用"
    'c.mine.count'    = "{0} 個"
    'c.reconnect'     = "一鍵連接記住的裝置"
    'c.detachAll'     = "全部中斷"
    'c.attach'        = "連接"
    'c.detach'        = "中斷"
    'c.port'          = "Port {0}"
    'c.from'          = "・來自 {0}"
    'c.remember'      = "記住這個裝置，下次自動連接"
    'c.empty.mine'    = "目前沒有連接任何裝置"
    'c.empty.unset'   = "先在上面輸入伺服器，按「連線」"
    'c.empty.down'    = "連不到 {0}`r`n確認伺服器端已安裝、兩台在同一個網路；`r`n虛擬機的話，伺服器端要勾選「Hyper-V 虛擬機」。"
    'c.empty.none'    = "伺服器目前沒有分享可用的裝置`r`n（或都已經被其他電腦使用中）"
    'c.remembered'    = "記住的裝置：{0}"
    'c.none'          = "（無）"
    'c.sep'           = "、"
    'c.needServer'    = "請輸入伺服器的電腦名稱或 IP"
    'c.attachFailed'  = "連接失敗：`r`n`r`n{0}`r`n`r`n剛安裝完的話，請先重新開機再試。"
    'c.cantReach'     = "連不到伺服器 {0}"
    'c.someFailed'    = "部分裝置連接失敗：`r`n`r`n{0}"
    'c.autoFailed'    = "設定失敗：{0}"
    'c.installed'     = "安裝完成！輸入伺服器的電腦名稱或 IP，按「連線」。`r`n如果之後連接失敗，請先重新開機。"
    'c.remove.confirm'= "確定要解除安裝 usbip-win2 嗎？"
    'c.remove.manual' = "請在接下來開啟的「程式和功能」視窗，手動移除 USBip。"
    'c.removed'       = "已解除安裝，建議重新開機。"
}
}
