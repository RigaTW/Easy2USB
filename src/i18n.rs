//! UI text in English and Traditional Chinese, and the language setting.
//! To add a language: add a table with the same keys, a `Lang` variant and a menu entry.

use crate::sys;
use serde_json::{Map, Value};
use std::fmt::Display;
use std::sync::atomic::{AtomicU8, Ordering};

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Lang {
    En = 0,
    ZhTw = 1,
}

impl Lang {
    pub fn code(self) -> &'static str {
        match self {
            Lang::En => "en",
            Lang::ZhTw => "zh-TW",
        }
    }
    pub fn native_name(self) -> &'static str {
        match self {
            Lang::En => "English",
            Lang::ZhTw => "正體中文",
        }
    }
}

/// What the user picked in the menu.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum LangSetting {
    Auto,
    Fixed(Lang),
}

static CURRENT: AtomicU8 = AtomicU8::new(0);

pub fn set_current(l: Lang) {
    CURRENT.store(l as u8, Ordering::Relaxed);
}

pub fn current() -> Lang {
    if CURRENT.load(Ordering::Relaxed) == 1 {
        Lang::ZhTw
    } else {
        Lang::En
    }
}

/// Chinese Windows (zh-TW, zh-HK, zh-CN …) → Traditional Chinese, anything else → English.
pub fn system_lang() -> Lang {
    #[cfg(windows)]
    {
        use windows_sys::Win32::Globalization::GetUserDefaultUILanguage;
        let id = unsafe { GetUserDefaultUILanguage() };
        if id & 0x3ff == 0x04 {
            return Lang::ZhTw;
        }
        Lang::En
    }
    #[cfg(not(windows))]
    {
        if std::env::var("LANG").unwrap_or_default().starts_with("zh") {
            Lang::ZhTw
        } else {
            Lang::En
        }
    }
}

pub fn resolve(s: LangSetting) -> Lang {
    match s {
        LangSetting::Auto => system_lang(),
        LangSetting::Fixed(l) => l,
    }
}

// ---------- settings.json (shared with the earlier PowerShell version) ----------

fn settings_path() -> std::path::PathBuf {
    sys::app_data_dir().join("settings.json")
}

fn read_settings() -> Map<String, Value> {
    std::fs::read_to_string(settings_path())
        .ok()
        .and_then(|s| serde_json::from_str::<Value>(s.trim_start_matches('\u{feff}')).ok())
        .and_then(|v| v.as_object().cloned())
        .unwrap_or_default()
}

fn write_setting(key: &str, value: Value) {
    let mut m = read_settings();
    m.insert(key.to_string(), value);
    let _ = std::fs::create_dir_all(sys::app_data_dir());
    if let Ok(s) = serde_json::to_string_pretty(&Value::Object(m)) {
        let _ = std::fs::write(settings_path(), s);
    }
}

pub fn load_lang_setting() -> LangSetting {
    match read_settings().get("Language").and_then(|v| v.as_str()) {
        Some("zh-TW") => LangSetting::Fixed(Lang::ZhTw),
        Some("en") => LangSetting::Fixed(Lang::En),
        _ => LangSetting::Auto,
    }
}

pub fn save_lang_setting(s: LangSetting) {
    let v = match s {
        LangSetting::Auto => "auto",
        LangSetting::Fixed(l) => l.code(),
    };
    write_setting("Language", Value::String(v.into()));
}

pub fn load_last_tab() -> Option<String> {
    read_settings().get("LastTab").and_then(|v| v.as_str()).map(|s| s.to_string())
}

pub fn save_last_tab(tab: &str) {
    write_setting("LastTab", Value::String(tab.into()));
}

// ---------- lookup ----------

fn lookup(table: &[(&'static str, &'static str)], key: &str) -> Option<&'static str> {
    table.iter().find(|(k, _)| *k == key).map(|(_, v)| *v)
}

/// Text for `key` in the current language (English if missing, then the key itself).
pub fn t(key: &str) -> String {
    let table = match current() {
        Lang::En => EN,
        Lang::ZhTw => ZH_TW,
    };
    lookup(table, key).or_else(|| lookup(EN, key)).unwrap_or(key).to_string()
}

/// Like `t`, replacing {0}, {1} … with `args`.
pub fn tf(key: &str, args: &[&dyn Display]) -> String {
    let mut s = t(key);
    for (i, a) in args.iter().enumerate() {
        s = s.replace(&format!("{{{}}}", i), &a.to_string());
    }
    s
}

pub static EN: &[(&str, &str)] = &[
    ("common.timeout", "Timed out: no response for {0} seconds"),
    ("app.title", "Easy2USB"),
    ("tab.server", "Share my USB"),
    ("tab.client", "Use remote USB"),
    ("g.install", "Install"),
    ("g.ok", "OK"),
    ("g.cancel", "Cancel"),
    ("g.yes", "Yes"),
    ("g.no", "No"),
    ("g.working", "Working…"),
    ("g.menu.lang", "語言 / Language"),
    ("g.lang.auto", "Follow system ({0})"),
    ("g.menu.check", "Check for updates"),
    ("g.menu.github", "GitHub project page"),
    ("g.menu.about", "About Easy2USB"),
    ("g.menu.repair", "Reinstall / repair"),
    ("g.upd.badge", "v{0} available · Update"),
    ("g.upd.confirm", "Update from v{0} to v{1}?\nEasy2USB will restart. Your shares and settings are kept."),
    ("g.upd.notes", "What's new"),
    ("g.upd.failed", "Update failed:\n{0}"),
    ("g.upd.checkFail", "Couldn't check for updates: {0}"),
    ("g.upd.latest", "You're on the latest version (v{0})."),
    ("g.upd.noExe", "The latest release (v{0}) can't be installed automatically. Please download it from the GitHub page."),
    ("g.about", "Easy2USB v{0}\n\nShare USB devices over your home network.\nOpen source: {1}\nBuilt on usbipd-win and usbip-win2 (both open source)."),
    ("g.setupFailed", "Setup didn't finish. Check the setup window for details."),
    ("g.uninstall.manual", "If it's still listed, remove it in Programs and Features."),
    // server
    ("s.title", "Share this PC's USB devices"),
    ("s.refresh", "Refresh"),
    ("s.menu.restart", "Restart service"),
    ("s.menu.remove", "Uninstall usbipd-win"),
    ("s.setup.title", "Server components aren't installed yet"),
    ("s.setup.body", "Install downloads usbipd-win (free, open source) and sets up the service and firewall.\nIt takes about a minute and needs internet access."),
    ("s.addr.head", "Other PCs connect to"),
    ("s.copy", "Copy"),
    ("s.copied", "Copied"),
    ("s.addr.note", "The PC name stays the same after a reboot, so it's best for VMs."),
    ("s.tag.lan", "LAN"),
    ("s.allow.head", "Who can connect"),
    ("s.allow.lan", "Same local network"),
    ("s.allow.default", "Default"),
    ("s.allow.hv", "Hyper-V VMs"),
    ("s.allow.hvOff", "Hyper-V VMs (Hyper-V not enabled)"),
    ("s.tip.head", "Tips"),
    ("s.tip1", "A device can be used by one PC at a time"),
    ("s.tip2", "Keep each USB in the same port so its BUSID stays the same"),
    ("s.tip3", "Don't share the keyboard or mouse you're using"),
    ("s.devices", "USB devices"),
    ("s.count", "{0} devices · {1} shared"),
    ("s.f.all", "All"),
    ("s.f.shared", "Shared"),
    ("s.f.inuse", "In use"),
    ("s.footer", "Force share is under ⋯ — use it when a device is busy on this PC and normal sharing fails."),
    ("s.st.none", "Not shared"),
    ("s.st.shared", "Shared · waiting"),
    ("s.st.forced", "Force-shared · waiting"),
    ("s.st.inuse", "In use"),
    ("s.btn.share", "Share"),
    ("s.btn.unshare", "Unshare"),
    ("s.btn.disconnect", "Disconnect"),
    ("s.more.force", "Force share"),
    ("s.more.copy", "Copy BUSID"),
    ("s.empty.filter", "No devices in this view"),
    ("s.empty.none", "No USB devices found"),
    ("s.svc.on", "● Service running"),
    ("s.svc.off", "● Service stopped"),
    ("s.loading", "Loading…"),
    ("s.force.confirm", "Force share {0}?\n\nThis PC can't use the device while it's shared, and some devices need a restart first.\nDon't force share the keyboard or mouse you're using!"),
    ("s.opFailed", "That didn't work:\n\n{0}"),
    ("s.opFailed.hint", "\n\nThe device may be busy on this PC. Try ⋯ → Force share."),
    ("s.hv.none", "No Hyper-V internal switch found.\nA VM on an external switch is like any other PC on the LAN and doesn't need this."),
    ("s.inst.title", "Install server components"),
    ("s.inst.hv", "Allow Hyper-V VMs to connect to this PC"),
    ("s.inst.private", "Change these Public networks to Private, so other PCs aren't blocked:"),
    ("s.inst.privateNote", "Only do this on your home network or another network you trust."),
    ("s.installed", "Installed! Click Share next to a device to share it."),
    ("s.remove.confirm", "Uninstall usbipd-win and remove the firewall rules?"),
    // client
    ("c.title", "Use remote USB devices"),
    ("c.auto", "Auto-connect at Windows sign-in"),
    ("c.menu.forget", "Forget remembered devices"),
    ("c.menu.remove", "Uninstall usbip-win2"),
    ("c.setup.title", "Client components aren't installed yet"),
    ("c.setup.body", "Install downloads usbip-win2 (free, open source) and adds a virtual USB driver.\nIt takes about a minute and needs internet access. If attaching fails afterwards, restart once."),
    ("c.server", "Server"),
    ("c.server.hint", "PC name or IP"),
    ("c.connect", "Connect"),
    ("c.conn.unset", "Not set"),
    ("c.conn.down", "● Can't connect"),
    ("c.conn.up", "● Connected"),
    ("c.conn.checking", "Checking…"),
    ("c.remote.head", "Shared by the server"),
    ("c.remote.count", "{0} available"),
    ("c.remote.footer", "Don't see a device? Click Share on the server, then refresh."),
    ("c.mine.head", "In use on this PC"),
    ("c.mine.count", "{0} attached"),
    ("c.reconnect", "Attach all remembered"),
    ("c.detachAll", "Disconnect all"),
    ("c.attach", "Attach"),
    ("c.detach", "Disconnect"),
    ("c.port", "Port {0}"),
    ("c.from", " · from {0}"),
    ("c.remember", "Remember and auto-connect next time"),
    ("c.empty.mine", "No devices attached"),
    ("c.empty.unset", "Enter the server above and click Connect"),
    ("c.empty.down", "Can't reach {0}\nCheck that the server is installed and both PCs are on the same network.\nFor a VM, tick 'Hyper-V VMs' on the server."),
    ("c.empty.none", "The server isn't sharing any available devices\n(or they're all in use by other PCs)"),
    ("c.remembered", "Remembered: {0}"),
    ("c.none", "(none)"),
    ("c.sep", ", "),
    ("c.needServer", "Enter the server's PC name or IP"),
    ("c.attachFailed", "Couldn't attach:\n\n{0}\n\nIf you just installed the client, restart and try again."),
    ("c.cantReach", "Can't reach server {0}"),
    ("c.autoFailed", "Couldn't set this up: {0}"),
    ("c.installed", "Installed! Enter the server's PC name or IP and click Connect.\nIf attaching fails later, restart once."),
    ("c.remove.confirm", "Uninstall usbip-win2?"),
];

pub static ZH_TW: &[(&str, &str)] = &[
    ("common.timeout", "逾時：超過 {0} 秒沒有回應"),
    ("app.title", "Easy2USB"),
    ("tab.server", "分享這台的 USB"),
    ("tab.client", "使用別台的 USB"),
    ("g.install", "安裝"),
    ("g.ok", "確定"),
    ("g.cancel", "取消"),
    ("g.yes", "是"),
    ("g.no", "否"),
    ("g.working", "處理中…"),
    ("g.menu.lang", "語言 / Language"),
    ("g.lang.auto", "跟隨系統（{0}）"),
    ("g.menu.check", "檢查更新"),
    ("g.menu.github", "GitHub 專案頁"),
    ("g.menu.about", "關於 Easy2USB"),
    ("g.menu.repair", "重新安裝／修復"),
    ("g.upd.badge", "有新版本 v{0}・立即更新"),
    ("g.upd.confirm", "要從 v{0} 更新到 v{1} 嗎？\nEasy2USB 會重新開啟，分享和連線設定都會保留。"),
    ("g.upd.notes", "更新內容"),
    ("g.upd.failed", "更新失敗：\n{0}"),
    ("g.upd.checkFail", "檢查更新失敗：{0}"),
    ("g.upd.latest", "目前已是最新版本（v{0}）。"),
    ("g.upd.noExe", "最新版本（v{0}）無法自動安裝，請到 GitHub 頁面下載。"),
    ("g.about", "Easy2USB v{0}\n\n透過家裡的網路分享 USB 裝置。\n開源專案：{1}\n使用 usbipd-win 與 usbip-win2（皆為開源專案）。"),
    ("g.setupFailed", "安裝沒有完成，請看安裝視窗裡的訊息。"),
    ("g.uninstall.manual", "如果還在清單裡，請到「程式和功能」手動移除。"),
    // server
    ("s.title", "分享這台電腦的 USB"),
    ("s.refresh", "重新整理"),
    ("s.menu.restart", "重新啟動服務"),
    ("s.menu.remove", "解除安裝 usbipd-win"),
    ("s.setup.title", "還沒安裝伺服器元件"),
    ("s.setup.body", "按下安裝後會自動下載 usbipd-win（開源、免費），並設定好服務和防火牆。\n大約一分鐘，需要網路。"),
    ("s.addr.head", "其他電腦輸入這個連線"),
    ("s.copy", "複製"),
    ("s.copied", "已複製"),
    ("s.addr.note", "電腦名稱重開機也不會變，虛擬機建議用這個。"),
    ("s.tag.lan", "區網"),
    ("s.allow.head", "允許誰連進來"),
    ("s.allow.lan", "同一個區網"),
    ("s.allow.default", "預設"),
    ("s.allow.hv", "Hyper-V 虛擬機"),
    ("s.allow.hvOff", "Hyper-V 虛擬機（未啟用 Hyper-V）"),
    ("s.tip.head", "小提醒"),
    ("s.tip1", "同一個裝置同時間只能給一台用"),
    ("s.tip2", "USB 固定插同一個孔，BUSID 才不會變"),
    ("s.tip3", "不要分享正在用的鍵盤或滑鼠"),
    ("s.devices", "USB 裝置"),
    ("s.count", "{0} 個・已分享 {1}"),
    ("s.f.all", "全部"),
    ("s.f.shared", "已分享"),
    ("s.f.inuse", "使用中"),
    ("s.footer", "「⋯」裡有強制分享：裝置被這台電腦的程式佔用、一般分享失敗時使用。"),
    ("s.st.none", "未分享"),
    ("s.st.shared", "已分享・等待連線"),
    ("s.st.forced", "已強制分享・等待連線"),
    ("s.st.inuse", "使用中"),
    ("s.btn.share", "分享"),
    ("s.btn.unshare", "取消分享"),
    ("s.btn.disconnect", "中斷"),
    ("s.more.force", "強制分享"),
    ("s.more.copy", "複製 BUSID"),
    ("s.empty.filter", "這個分類目前沒有裝置"),
    ("s.empty.none", "沒有偵測到 USB 裝置"),
    ("s.svc.on", "● 服務執行中"),
    ("s.svc.off", "● 服務未執行"),
    ("s.loading", "讀取中…"),
    ("s.force.confirm", "強制分享 {0}？\n\n這台電腦本身會暫時不能用這個裝置，有些裝置要重開機才生效。\n不要強制分享正在用的鍵盤或滑鼠！"),
    ("s.opFailed", "操作失敗：\n\n{0}"),
    ("s.opFailed.hint", "\n\n裝置可能被這台電腦的程式佔用，可以改用「⋯ → 強制分享」。"),
    ("s.hv.none", "找不到 Hyper-V 內部虛擬交換器。\n虛擬機如果用「外部交換器」，就跟一般區網電腦一樣，不需要這個設定。"),
    ("s.inst.title", "安裝伺服器元件"),
    ("s.inst.hv", "允許 Hyper-V 虛擬機連到這台電腦"),
    ("s.inst.private", "把下列「公用」網路改成「私人」，其他電腦才不會被擋住："),
    ("s.inst.privateNote", "只在家裡或信任的網路才建議改。"),
    ("s.installed", "安裝完成！在清單裡按「分享」，就能把 USB 分享出去。"),
    ("s.remove.confirm", "確定要解除安裝 usbipd-win，並移除防火牆規則嗎？"),
    // client
    ("c.title", "使用遠端的 USB"),
    ("c.auto", "登入 Windows 時自動連接"),
    ("c.menu.forget", "清除記住的裝置"),
    ("c.menu.remove", "解除安裝 usbip-win2"),
    ("c.setup.title", "還沒安裝使用者端元件"),
    ("c.setup.body", "按下安裝後會自動下載 usbip-win2（開源、免費），並安裝虛擬 USB 驅動。\n大約一分鐘，需要網路；裝完如果連接失敗，請重新開機一次。"),
    ("c.server", "伺服器"),
    ("c.server.hint", "電腦名稱或 IP"),
    ("c.connect", "連線"),
    ("c.conn.unset", "未設定"),
    ("c.conn.down", "● 連不到"),
    ("c.conn.up", "● 已連線"),
    ("c.conn.checking", "連線中…"),
    ("c.remote.head", "伺服器分享的裝置"),
    ("c.remote.count", "{0} 個可連接"),
    ("c.remote.footer", "看不到裝置？先到伺服器端按「分享」，再按重新整理。"),
    ("c.mine.head", "這台電腦正在用"),
    ("c.mine.count", "{0} 個"),
    ("c.reconnect", "一鍵連接記住的裝置"),
    ("c.detachAll", "全部中斷"),
    ("c.attach", "連接"),
    ("c.detach", "中斷"),
    ("c.port", "Port {0}"),
    ("c.from", "・來自 {0}"),
    ("c.remember", "記住這個裝置，下次自動連接"),
    ("c.empty.mine", "目前沒有連接任何裝置"),
    ("c.empty.unset", "先在上面輸入伺服器，按「連線」"),
    ("c.empty.down", "連不到 {0}\n確認伺服器端已安裝、兩台在同一個網路；\n虛擬機的話，伺服器端要勾選「Hyper-V 虛擬機」。"),
    ("c.empty.none", "伺服器目前沒有分享可用的裝置\n（或都已經被其他電腦使用中）"),
    ("c.remembered", "記住的裝置：{0}"),
    ("c.none", "（無）"),
    ("c.sep", "、"),
    ("c.needServer", "請輸入伺服器的電腦名稱或 IP"),
    ("c.attachFailed", "連接失敗：\n\n{0}\n\n剛安裝完的話，請先重新開機再試。"),
    ("c.cantReach", "連不到伺服器 {0}"),
    ("c.autoFailed", "設定失敗：{0}"),
    ("c.installed", "安裝完成！輸入伺服器的電腦名稱或 IP，按「連線」。\n如果之後連接失敗，請先重新開機。"),
    ("c.remove.confirm", "確定要解除安裝 usbip-win2 嗎？"),
];

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn tables_match() {
        for (k, v) in EN {
            let z = lookup(ZH_TW, k).unwrap_or_else(|| panic!("zh-TW missing {k}"));
            for i in 0..4 {
                let p = format!("{{{}}}", i);
                assert_eq!(v.contains(&p), z.contains(&p), "placeholder {p} in {k}");
            }
        }
        for (k, _) in ZH_TW {
            assert!(lookup(EN, k).is_some(), "en missing {k}");
        }
    }
}
