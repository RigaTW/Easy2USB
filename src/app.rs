//! The Easy2USB window: one app, two tabs ("Share my USB" / "Use remote USB").

use crate::client::{self, Reach};
use crate::i18n::{self, t, tf, Lang, LangSetting};
use crate::server::{self, DevState};
use crate::setup::{self, Side};
use crate::sys;
use crate::update::{self, Release};
use eframe::egui::{
    self, Align, Align2, Color32, FontData, FontDefinitions, FontFamily, FontId, Frame, Label, Layout, Margin,
    RichText, Rounding, ScrollArea, Sense, Stroke, TextEdit, Ui, Vec2,
};
use std::sync::mpsc::{channel, Receiver, Sender};
use std::time::{Duration, Instant};

// ---------- colours ----------
const BG: Color32 = Color32::from_rgb(0xEE, 0xF1, 0xF5);
const CARD: Color32 = Color32::WHITE;
const BORDER: Color32 = Color32::from_rgb(0xE2, 0xE7, 0xEE);
const LINE: Color32 = Color32::from_rgb(0xEE, 0xF1, 0xF4);
const SOFT: Color32 = Color32::from_rgb(0xF3, 0xF6, 0xFA);
const TEXT: Color32 = Color32::from_rgb(0x1B, 0x24, 0x30);
const MUTED: Color32 = Color32::from_rgb(0x5B, 0x66, 0x75);
const BTN_BORDER: Color32 = Color32::from_rgb(0xCD, 0xD4, 0xDE);
const ACCENT: Color32 = Color32::from_rgb(0x25, 0x63, 0xEB);
const GREEN: Color32 = Color32::from_rgb(0x17, 0x66, 0x3F);
const GREEN_BG: Color32 = Color32::from_rgb(0xE3, 0xF3, 0xEA);
const BLUE: Color32 = Color32::from_rgb(0x1D, 0x4E, 0xD8);
const BLUE_BG: Color32 = Color32::from_rgb(0xE1, 0xEA, 0xFE);
const ROW_HI: Color32 = Color32::from_rgb(0xF5, 0xF8, 0xFF);
const GRAY: Color32 = Color32::from_rgb(0x4A, 0x55, 0x65);
const GRAY_BG: Color32 = Color32::from_rgb(0xEE, 0xF1, 0xF5);
const AMBER: Color32 = Color32::from_rgb(0x8A, 0x4B, 0x00);
const AMBER_BG: Color32 = Color32::from_rgb(0xFF, 0xF1, 0xDC);
const RED: Color32 = Color32::from_rgb(0xB4, 0x23, 0x18);
const RED_BG: Color32 = Color32::from_rgb(0xFD, 0xEC, 0xEA);
const PURPLE: Color32 = Color32::from_rgb(0x5B, 0x21, 0xB6);
const PURPLE_BG: Color32 = Color32::from_rgb(0xED, 0xE9, 0xFE);

const ICON_FAMILY: &str = "icons";
const BOLD_FAMILY: &str = "bold";

pub fn run() {
    let icon = egui::IconData { rgba: include_bytes!("../assets/icon64.rgba").to_vec(), width: 64, height: 64 };
    let options = eframe::NativeOptions {
        viewport: egui::ViewportBuilder::default()
            .with_title("Easy2USB")
            .with_inner_size([1120.0, 740.0])
            .with_min_inner_size([980.0, 640.0])
            .with_icon(icon),
        ..Default::default()
    };
    let _ = eframe::run_native("Easy2USB", options, Box::new(|cc| Ok(Box::new(App::new(cc)))));
}

// ---------- state ----------

#[derive(Clone, Copy, PartialEq, Eq)]
enum Tab {
    Server,
    Client,
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum Filter {
    All,
    Shared,
    InUse,
}

enum Msg {
    Server(server::Snapshot),
    Devices(Vec<server::Device>),
    Client(client::Snapshot),
    Attached(Vec<client::Attached>),
    Remote(client::RemoteSnapshot),
    ServerOp { error: Option<String> },
    ClientOp { errors: Vec<String>, attached_ok: Vec<String> },
    HvSet(bool),
    AutoSet(Result<(), String>),
    Setup { tab: Tab, uninstall: bool, code: i32 },
    Update { result: Result<Option<Release>, String>, manual: bool },
    UpdateApplied(Result<(), String>),
}

enum Dialog {
    Info(String),
    Error(String),
    Confirm { text: String, action: Action },
    InstallServer { hv: bool, private: bool },
    Update(Release),
}

#[derive(Clone)]
enum Action {
    ForceShare(String),
    RemoveServer,
    RemoveClient,
}

/// What the user clicked this frame; carried out after drawing.
enum Ui2 {
    Tab(Tab),
    Filter(Filter),
    RefreshServer,
    RefreshClient,
    Bind(String),
    Unbind(String),
    Ask(String, Action),
    Copy(String),
    SetHv(bool),
    InstallServerAsk,
    InstallClient,
    RestartService,
    Connect,
    Attach(String),
    Detach(String),
    DetachAll,
    Reconnect,
    Remember(String, bool),
    SetAuto(bool),
    Forget,
    CheckUpdate,
    OpenGithub,
    About,
    SetLang(LangSetting),
    ShowUpdate,
}

pub struct App {
    tab: Tab,
    filter: Filter,
    tx: Sender<(Msg, bool)>,
    rx: Receiver<(Msg, bool)>,
    ctx: egui::Context,
    busy: usize,
    server: Option<server::Snapshot>,
    client: Option<client::Snapshot>,
    remote: Option<client::RemoteSnapshot>,
    remote_checking: bool,
    cfg: client::Config,
    server_input: String,
    dialog: Option<Dialog>,
    update: Option<Release>,
    copied_at: Option<Instant>,
    icons: bool,
    last_light: Instant,
    light_pending: bool,
}

impl App {
    fn new(cc: &eframe::CreationContext<'_>) -> Self {
        let icons = setup_fonts(&cc.egui_ctx);
        setup_style(&cc.egui_ctx);
        let (tx, rx) = channel();
        let cfg = client::Config::load();
        let tab = match i18n::load_last_tab().as_deref() {
            Some("client") => Tab::Client,
            _ => Tab::Server,
        };
        let mut app = App {
            tab,
            filter: Filter::All,
            tx,
            rx,
            ctx: cc.egui_ctx.clone(),
            busy: 0,
            server: None,
            client: None,
            remote: None,
            remote_checking: false,
            server_input: cfg.server.clone(),
            cfg,
            dialog: None,
            update: None,
            copied_at: None,
            icons,
            last_light: Instant::now(),
            light_pending: false,
        };
        #[cfg(feature = "demo")]
        {
            demo::fill(&mut app);
            return app;
        }
        #[allow(unreachable_code)]
        {
            app.refresh_server();
            app.refresh_client();
            app.spawn(|| Msg::Update { result: update::check(), manual: false }, false);
            app
        }
    }

    /// Run `f` on a worker thread. `counts` = keep action buttons disabled until it finishes.
    fn spawn(&mut self, f: impl FnOnce() -> Msg + Send + 'static, counts: bool) {
        if counts {
            self.busy += 1;
        }
        let tx = self.tx.clone();
        let ctx = self.ctx.clone();
        std::thread::spawn(move || {
            let m = f();
            let _ = tx.send((m, counts));
            ctx.request_repaint();
        });
    }

    fn refresh_server(&mut self) {
        self.spawn(|| Msg::Server(server::snapshot()), true);
    }

    fn refresh_client(&mut self) {
        self.spawn(|| Msg::Client(client::snapshot()), true);
        self.refresh_remote();
    }

    fn refresh_remote(&mut self) {
        let s = self.cfg.server.clone();
        self.remote_checking = true;
        self.spawn(move || Msg::Remote(client::remote_snapshot(&s)), true);
    }

    fn poll(&mut self) {
        while let Ok((m, counted)) = self.rx.try_recv() {
            if counted {
                self.busy = self.busy.saturating_sub(1);
            }
            self.handle(m);
        }
    }

    fn handle(&mut self, m: Msg) {
        match m {
            Msg::Server(s) => self.server = Some(s),
            Msg::Devices(d) => {
                self.light_pending = false;
                if let Some(s) = self.server.as_mut() {
                    s.devices = d;
                }
            }
            Msg::Client(c) => self.client = Some(c),
            Msg::Attached(a) => {
                self.light_pending = false;
                if let Some(c) = self.client.as_mut() {
                    c.attached = a;
                }
            }
            Msg::Remote(r) => {
                self.remote_checking = false;
                self.remote = Some(r);
            }
            Msg::ServerOp { error } => {
                if let Some(e) = error {
                    self.dialog = Some(Dialog::Error(e));
                }
                self.refresh_server();
            }
            Msg::ClientOp { errors, attached_ok } => {
                for b in attached_ok {
                    self.cfg.remember(&b, true);
                }
                self.cfg.save();
                if !errors.is_empty() {
                    self.dialog = Some(Dialog::Error(tf("c.attachFailed", &[&errors.join("\n")])));
                }
                self.refresh_client();
            }
            Msg::HvSet(ok) => {
                if !ok {
                    self.dialog = Some(Dialog::Error(t("s.hv.none")));
                }
                self.refresh_server();
            }
            Msg::AutoSet(r) => {
                if let Err(e) = r {
                    self.dialog = Some(Dialog::Error(tf("c.autoFailed", &[&e])));
                }
                self.spawn(|| Msg::Client(client::snapshot()), true);
            }
            Msg::Setup { tab, uninstall, code } => {
                if code != 0 {
                    let text = if uninstall { t("g.uninstall.manual") } else { t("g.setupFailed") };
                    self.dialog = Some(Dialog::Error(text));
                } else if !uninstall {
                    self.dialog = Some(Dialog::Info(t(if tab == Tab::Server { "s.installed" } else { "c.installed" })));
                }
                match tab {
                    Tab::Server => self.refresh_server(),
                    Tab::Client => self.refresh_client(),
                }
            }
            Msg::Update { result, manual } => match result {
                Ok(Some(r)) => {
                    self.update = Some(r.clone());
                    if manual {
                        self.dialog = Some(Dialog::Update(r));
                    }
                }
                Ok(None) => {
                    if manual {
                        self.dialog = Some(Dialog::Info(tf("g.upd.latest", &[&update::VERSION])));
                    }
                }
                Err(e) => {
                    if manual {
                        self.dialog = Some(Dialog::Error(tf("g.upd.checkFail", &[&e])));
                    }
                }
            },
            Msg::UpdateApplied(r) => match r {
                Ok(()) => std::process::exit(0),
                Err(e) => self.dialog = Some(Dialog::Error(tf("g.upd.failed", &[&e]))),
            },
        }
    }

    /// Cheap periodic refresh so "in use" states stay current.
    fn light_refresh(&mut self) {
        if self.busy > 0 || self.light_pending || self.dialog.is_some() || self.last_light.elapsed() < Duration::from_secs(6) {
            return;
        }
        self.last_light = Instant::now();
        match self.tab {
            Tab::Server => {
                if let Some(exe) = self.server.as_ref().filter(|s| s.installed).and_then(|_| server::usbipd_exe()) {
                    self.light_pending = true;
                    self.spawn(move || Msg::Devices(server::devices(&exe)), false);
                }
            }
            Tab::Client => {
                if self.client.as_ref().map_or(false, |c| c.installed) {
                    self.light_pending = true;
                    self.spawn(|| Msg::Attached(client::attached()), false);
                }
            }
        }
    }

    fn act(&mut self, a: Ui2) {
        match a {
            Ui2::Tab(tab) => {
                self.tab = tab;
                i18n::save_last_tab(if tab == Tab::Server { "server" } else { "client" });
            }
            Ui2::Filter(f) => self.filter = f,
            Ui2::RefreshServer => self.refresh_server(),
            Ui2::RefreshClient => self.refresh_client(),
            Ui2::Bind(b) => self.spawn(
                move || {
                    let o = server::bind(&b, false);
                    Msg::ServerOp {
                        error: (!o.ok()).then(|| tf("s.opFailed", &[&o.out]) + &t("s.opFailed.hint")),
                    }
                },
                true,
            ),
            Ui2::Unbind(b) => self.spawn(
                move || {
                    let o = server::unbind(&b);
                    Msg::ServerOp { error: (!o.ok()).then(|| tf("s.opFailed", &[&o.out])) }
                },
                true,
            ),
            Ui2::Ask(text, action) => self.dialog = Some(Dialog::Confirm { text, action }),
            Ui2::Copy(s) => {
                self.ctx.copy_text(s);
                self.copied_at = Some(Instant::now());
            }
            Ui2::SetHv(on) => self.spawn(move || Msg::HvSet(server::set_hyperv_rule(on)), true),
            Ui2::InstallServerAsk => {
                let hv = self.server.as_ref().map_or(false, |s| s.net.hyperv);
                self.dialog = Some(Dialog::InstallServer { hv, private: false });
            }
            Ui2::InstallClient => self.spawn(
                || Msg::Setup { tab: Tab::Client, uninstall: false, code: setup::run(Side::Client, false, false, false) },
                true,
            ),
            Ui2::RestartService => self.spawn(
                || {
                    let o = server::restart_service();
                    Msg::ServerOp { error: (!o.ok()).then(|| tf("s.opFailed", &[&o.out])) }
                },
                true,
            ),
            Ui2::Connect => {
                let h = self.server_input.trim().to_string();
                if h.is_empty() {
                    self.dialog = Some(Dialog::Info(t("c.needServer")));
                    return;
                }
                if self.cfg.server != h {
                    self.cfg.server = h;
                    self.cfg.save();
                }
                self.refresh_remote();
            }
            Ui2::Attach(b) => {
                let server = self.cfg.server.clone();
                self.spawn(
                    move || {
                        let o = client::attach(&server, &b);
                        if o.ok() {
                            Msg::ClientOp { errors: vec![], attached_ok: vec![b] }
                        } else {
                            Msg::ClientOp { errors: vec![format!("{}: {}", b, o.out)], attached_ok: vec![] }
                        }
                    },
                    true,
                );
            }
            Ui2::Detach(port) => self.spawn(
                move || {
                    let _ = client::detach(&port);
                    Msg::ClientOp { errors: vec![], attached_ok: vec![] }
                },
                true,
            ),
            Ui2::DetachAll => self.spawn(
                || {
                    for a in client::attached() {
                        let _ = client::detach(&a.port);
                    }
                    Msg::ClientOp { errors: vec![], attached_ok: vec![] }
                },
                true,
            ),
            Ui2::Reconnect => {
                let cfg = self.cfg.clone();
                self.spawn(
                    move || {
                        if !client::test_port(&cfg.server) {
                            return Msg::ClientOp { errors: vec![tf("c.cantReach", &[&cfg.server])], attached_ok: vec![] };
                        }
                        let have: Vec<String> = client::attached().into_iter().map(|a| a.busid).collect();
                        let mut errors = vec![];
                        let mut ok = vec![];
                        for b in cfg.devices.iter().filter(|d| !have.contains(d)) {
                            let o = client::attach(&cfg.server, b);
                            if o.ok() {
                                ok.push(b.clone());
                            } else {
                                errors.push(format!("{}: {}", b, o.out));
                            }
                        }
                        Msg::ClientOp { errors, attached_ok: ok }
                    },
                    true,
                );
            }
            Ui2::Remember(b, on) => {
                self.cfg.remember(&b, on);
                self.cfg.save();
            }
            Ui2::SetAuto(on) => {
                if let Some(c) = self.client.as_mut() {
                    c.autoconnect = on;
                }
                self.spawn(move || Msg::AutoSet(client::set_autoconnect(on)), true);
            }
            Ui2::Forget => {
                self.cfg.devices.clear();
                self.cfg.save();
            }
            Ui2::CheckUpdate => self.spawn(|| Msg::Update { result: update::check(), manual: true }, true),
            Ui2::OpenGithub => sys::open_url(&update::repo_url()),
            Ui2::About => self.dialog = Some(Dialog::Info(tf("g.about", &[&update::VERSION, &update::repo_url()]))),
            Ui2::SetLang(s) => {
                i18n::save_lang_setting(s);
                i18n::set_current(i18n::resolve(s));
                setup_fonts(&self.ctx);
            }
            Ui2::ShowUpdate => {
                if let Some(r) = self.update.clone() {
                    self.dialog = Some(Dialog::Update(r));
                }
            }
        }
    }

    fn confirm(&mut self, action: Action) {
        match action {
            Action::ForceShare(b) => self.spawn(
                move || {
                    let o = server::bind(&b, true);
                    Msg::ServerOp { error: (!o.ok()).then(|| tf("s.opFailed", &[&o.out])) }
                },
                true,
            ),
            Action::RemoveServer => self.spawn(
                || Msg::Setup { tab: Tab::Server, uninstall: true, code: setup::run(Side::Server, true, false, false) },
                true,
            ),
            Action::RemoveClient => self.spawn(
                || Msg::Setup { tab: Tab::Client, uninstall: true, code: setup::run(Side::Client, true, false, false) },
                true,
            ),
        }
    }
}

impl eframe::App for App {
    fn update(&mut self, ctx: &egui::Context, _frame: &mut eframe::Frame) {
        self.poll();
        self.light_refresh();
        ctx.request_repaint_after(Duration::from_secs(2));

        let mut act: Option<Ui2> = None;
        let modal = self.dialog.is_some();

        egui::TopBottomPanel::top("top")
            .frame(Frame::none().fill(CARD).inner_margin(Margin::symmetric(20.0, 10.0)).stroke(Stroke::new(1.0_f32, BORDER)))
            .show(ctx, |ui| {
                if modal {
                    ui.disable();
                }
                self.top_bar(ui, &mut act);
            });

        egui::CentralPanel::default().frame(Frame::none().fill(BG).inner_margin(Margin::same(20.0))).show(ctx, |ui| {
            if modal {
                ui.disable();
            }
            match self.tab {
                Tab::Server => self.server_page(ui, &mut act),
                Tab::Client => self.client_page(ui, &mut act),
            }
        });

        self.dialogs(ctx);

        if let Some(a) = act {
            self.act(a);
        }
    }
}

// ---------- drawing helpers ----------

fn bold(text: impl Into<String>, size: f32) -> RichText {
    RichText::new(text).family(FontFamily::Name(BOLD_FAMILY.into())).size(size).color(TEXT)
}

fn small(text: impl Into<String>) -> RichText {
    RichText::new(text).size(12.5).color(MUTED)
}

fn card<R>(ui: &mut Ui, add: impl FnOnce(&mut Ui) -> R) -> R {
    Frame::none()
        .fill(CARD)
        .stroke(Stroke::new(1.0_f32, BORDER))
        .rounding(Rounding::same(12.0))
        .inner_margin(Margin::same(16.0))
        .show(ui, add)
        .inner
}

fn pill(ui: &mut Ui, text: &str, fg: Color32, bg: Color32) {
    Frame::none().fill(bg).rounding(Rounding::same(10.0)).inner_margin(Margin::symmetric(8.0, 3.0)).show(ui, |ui| {
        ui.label(RichText::new(text).size(12.5).color(fg));
    });
}

fn primary(ui: &mut Ui, text: &str, width: f32, enabled: bool) -> bool {
    let b = egui::Button::new(RichText::new(text).color(Color32::WHITE).size(14.0))
        .fill(ACCENT)
        .rounding(Rounding::same(8.0))
        .min_size(Vec2::new(width, 34.0));
    ui.add_enabled_ui(enabled, |ui| ui.add_sized([width, 34.0], b)).inner.clicked()
}

fn secondary(ui: &mut Ui, text: &str, width: f32, enabled: bool) -> bool {
    let b = egui::Button::new(RichText::new(text).color(TEXT).size(14.0))
        .fill(CARD)
        .stroke(Stroke::new(1.0_f32, BTN_BORDER))
        .rounding(Rounding::same(8.0))
        .min_size(Vec2::new(width, 34.0));
    ui.add_enabled_ui(enabled, |ui| ui.add_sized([width, 34.0], b)).inner.clicked()
}

fn glyph_for(desc: &str) -> char {
    let d = desc.to_lowercase();
    let has = |words: &[&str]| words.iter().any(|w| d.contains(w));
    if has(&["序列", "serial", "com", "ch340", "cp210", "ftdi", "arduino"]) {
        '\u{E756}'
    } else if has(&["鍵盤", "keyboard"]) {
        '\u{E765}'
    } else if has(&["滑鼠", "mouse"]) {
        '\u{E962}'
    } else if has(&["輸入", "input", "hid", "gamepad", "xbox", "手把"]) {
        '\u{E7FC}'
    } else if has(&["audio", "音訊", "headset", "耳機", "speaker", "喇叭"]) {
        '\u{E7F6}'
    } else if has(&["bluetooth", "藍牙"]) {
        '\u{E702}'
    } else if has(&["ethernet", "gbe", "fe family", "lan", "網路", "network", "wi-fi", "wifi"]) {
        '\u{E839}'
    } else if has(&["camera", "webcam", "相機", "攝影"]) {
        '\u{E722}'
    } else if has(&["storage", "大容量", "mass", "disk", "磁碟", "flash"]) {
        '\u{EDA2}'
    } else if has(&["printer", "印表機"]) {
        '\u{E749}'
    } else if has(&["led", "aura", "rgb", "light"]) {
        '\u{E781}'
    } else {
        '\u{E88E}'
    }
}

impl App {
    fn icon_text(&self, glyph: char, fallback: &str, size: f32, color: Color32) -> RichText {
        if self.icons {
            RichText::new(glyph.to_string()).family(FontFamily::Name(ICON_FAMILY.into())).size(size).color(color)
        } else {
            RichText::new(fallback).size(size).color(color)
        }
    }

    fn icon_box(&self, ui: &mut Ui, desc: &str, fg: Color32, bg: Color32) {
        Frame::none().fill(bg).rounding(Rounding::same(8.0)).show(ui, |ui| {
            ui.add_sized([36.0, 36.0], Label::new(self.icon_text(glyph_for(desc), "▪", 16.0, fg)));
        });
    }

    fn row_sep(ui: &mut Ui) {
        let r = ui.available_rect_before_wrap();
        ui.painter().hline(r.x_range(), r.top(), Stroke::new(1.0_f32, LINE));
    }

    // ---------- top bar ----------

    fn top_bar(&mut self, ui: &mut Ui, act: &mut Option<Ui2>) {
        ui.horizontal(|ui| {
            ui.label(bold("Easy2USB", 18.0));
            ui.add_space(18.0);
            Frame::none().fill(GRAY_BG).rounding(Rounding::same(10.0)).inner_margin(Margin::same(3.0)).show(ui, |ui| {
                ui.spacing_mut().item_spacing.x = 3.0;
                for (tab, key) in [(Tab::Server, "tab.server"), (Tab::Client, "tab.client")] {
                    let on = self.tab == tab;
                    let text = if on { bold(t(key), 14.5) } else { RichText::new(t(key)).size(14.5).color(GRAY) };
                    let b = egui::Button::new(text)
                        .fill(if on { CARD } else { GRAY_BG })
                        .stroke(Stroke::NONE)
                        .rounding(Rounding::same(8.0))
                        .min_size(Vec2::new(150.0, 32.0));
                    if ui.add(b).clicked() && !on {
                        *act = Some(Ui2::Tab(tab));
                    }
                }
            });

            ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                let gear = self.icon_text('\u{E713}', "☰", 16.0, TEXT);
                ui.menu_button(gear, |ui| self.settings_menu(ui, act));
                ui.label(small(format!("v{}", update::VERSION)));
                if let Some(r) = &self.update {
                    let b = egui::Button::new(RichText::new(tf("g.upd.badge", &[&r.version])).color(AMBER).size(13.5))
                        .fill(AMBER_BG)
                        .stroke(Stroke::NONE)
                        .rounding(Rounding::same(14.0));
                    if ui.add(b).clicked() {
                        *act = Some(Ui2::ShowUpdate);
                    }
                }
                if self.busy > 0 {
                    ui.spinner();
                }
            });
        });
    }

    fn settings_menu(&mut self, ui: &mut Ui, act: &mut Option<Ui2>) {
        ui.set_min_width(220.0);
        ui.menu_button(t("g.menu.lang"), |ui| {
            let cur = i18n::load_lang_setting();
            let opts = [
                (LangSetting::Auto, tf("g.lang.auto", &[&i18n::system_lang().native_name()])),
                (LangSetting::Fixed(Lang::ZhTw), Lang::ZhTw.native_name().to_string()),
                (LangSetting::Fixed(Lang::En), Lang::En.native_name().to_string()),
            ];
            for (s, label) in opts {
                if ui.radio(cur == s, label).clicked() {
                    *act = Some(Ui2::SetLang(s));
                    ui.close_menu();
                }
            }
        });
        ui.separator();
        let busy = self.busy > 0;
        match self.tab {
            Tab::Server => {
                let installed = self.server.as_ref().map_or(false, |s| s.installed);
                if ui.add_enabled(installed && !busy, egui::Button::new(t("s.menu.restart"))).clicked() {
                    *act = Some(Ui2::RestartService);
                    ui.close_menu();
                }
                if ui.add_enabled(!busy, egui::Button::new(t("g.menu.repair"))).clicked() {
                    *act = Some(Ui2::InstallServerAsk);
                    ui.close_menu();
                }
                if ui.add_enabled(installed && !busy, egui::Button::new(t("s.menu.remove"))).clicked() {
                    *act = Some(Ui2::Ask(t("s.remove.confirm"), Action::RemoveServer));
                    ui.close_menu();
                }
            }
            Tab::Client => {
                let installed = self.client.as_ref().map_or(false, |c| c.installed);
                if ui.button(t("c.menu.forget")).clicked() {
                    *act = Some(Ui2::Forget);
                    ui.close_menu();
                }
                if ui.add_enabled(!busy, egui::Button::new(t("g.menu.repair"))).clicked() {
                    *act = Some(Ui2::InstallClient);
                    ui.close_menu();
                }
                if ui.add_enabled(installed && !busy, egui::Button::new(t("c.menu.remove"))).clicked() {
                    *act = Some(Ui2::Ask(t("c.remove.confirm"), Action::RemoveClient));
                    ui.close_menu();
                }
            }
        }
        ui.separator();
        if ui.add_enabled(!busy, egui::Button::new(t("g.menu.check"))).clicked() {
            *act = Some(Ui2::CheckUpdate);
            ui.close_menu();
        }
        if ui.button(t("g.menu.github")).clicked() {
            *act = Some(Ui2::OpenGithub);
            ui.close_menu();
        }
        if ui.button(t("g.menu.about")).clicked() {
            *act = Some(Ui2::About);
            ui.close_menu();
        }
    }

    fn setup_card(&self, ui: &mut Ui, title: &str, body: &str, on_install: Ui2, act: &mut Option<Ui2>) {
        let busy = self.busy > 0;
        card(ui, |ui| {
            ui.set_min_size(ui.available_size());
            ui.vertical_centered(|ui| {
                ui.add_space(ui.available_height() * 0.25);
                ui.label(bold(title, 24.0));
                ui.add_space(10.0);
                ui.label(RichText::new(body).size(14.5).color(MUTED));
                ui.add_space(22.0);
                let b = egui::Button::new(bold(t("g.install"), 16.0).color(Color32::WHITE))
                    .fill(ACCENT)
                    .rounding(Rounding::same(10.0))
                    .min_size(Vec2::new(200.0, 46.0));
                if ui.add_enabled(!busy, b).clicked() {
                    *act = Some(on_install);
                }
            });
        });
    }

    fn loading(ui: &mut Ui) {
        ui.vertical_centered(|ui| {
            ui.add_space(ui.available_height() * 0.4);
            ui.spinner();
            ui.label(small(t("s.loading")));
        });
    }

    // ---------- server page ----------

    fn server_page(&mut self, ui: &mut Ui, act: &mut Option<Ui2>) {
        let Some(s) = self.server.clone() else {
            Self::loading(ui);
            return;
        };
        if !s.installed {
            self.setup_card(ui, &t("s.setup.title"), &t("s.setup.body"), Ui2::InstallServerAsk, act);
            return;
        }
        let busy = self.busy > 0;

        ui.horizontal(|ui| {
            ui.label(bold(t("s.title"), 22.0));
            ui.add_space(6.0);
            if s.net.service_running {
                pill(ui, &t("s.svc.on"), GREEN, GREEN_BG);
            } else {
                pill(ui, &t("s.svc.off"), AMBER, AMBER_BG);
            }
            ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                if secondary(ui, &t("s.refresh"), 110.0, !busy) {
                    *act = Some(Ui2::RefreshServer);
                }
            });
        });
        ui.add_space(14.0);

        let h = ui.available_height() - 8.0;
        ui.horizontal_top(|ui| {
            // left column
            ui.allocate_ui_with_layout(Vec2::new(300.0, h), Layout::top_down(Align::Min), |ui| {
                card(ui, |ui| {
                    ui.set_width(268.0);
                    ui.label(small(t("s.addr.head")));
                    ui.add_space(8.0);
                    Frame::none().fill(SOFT).rounding(Rounding::same(8.0)).inner_margin(Margin::symmetric(12.0, 8.0)).show(ui, |ui| {
                        ui.horizontal(|ui| {
                            ui.add(Label::new(RichText::new(sys::computer_name()).font(FontId::monospace(16.0)).color(TEXT)).truncate());
                            ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                                let copied = self.copied_at.map_or(false, |t| t.elapsed() < Duration::from_secs(2));
                                let label = if copied { t("s.copied") } else { t("s.copy") };
                                let b = egui::Button::new(RichText::new(label).color(Color32::WHITE).size(13.0))
                                    .fill(ACCENT)
                                    .rounding(Rounding::same(6.0));
                                if ui.add(b).clicked() {
                                    *act = Some(Ui2::Copy(sys::computer_name()));
                                }
                            });
                        });
                    });
                    ui.add_space(6.0);
                    ui.label(small(t("s.addr.note")));
                    ui.add_space(6.0);
                    ui.separator();
                    for ip in &s.net.ips {
                        ui.horizontal(|ui| {
                            ui.label(RichText::new(&ip.ip).font(FontId::monospace(13.5)).color(TEXT)).on_hover_text(&ip.alias);
                            ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                                if ip.vm {
                                    pill(ui, "Hyper-V", PURPLE, PURPLE_BG);
                                } else {
                                    pill(ui, &t("s.tag.lan"), GRAY, GRAY_BG);
                                }
                            });
                        });
                    }
                });
                ui.add_space(14.0);
                card(ui, |ui| {
                    ui.set_width(268.0);
                    ui.label(small(t("s.allow.head")));
                    ui.add_space(6.0);
                    ui.horizontal(|ui| {
                        let mut on = true;
                        ui.add_enabled(false, egui::Checkbox::new(&mut on, RichText::new(t("s.allow.lan")).size(14.0)));
                        ui.with_layout(Layout::right_to_left(Align::Center), |ui| ui.label(small(t("s.allow.default"))));
                    });
                    ui.add_space(4.0);
                    let mut hv = s.net.hv_rule;
                    let label = if s.net.hyperv { t("s.allow.hv") } else { t("s.allow.hvOff") };
                    if ui
                        .add_enabled(s.net.hyperv && !busy, egui::Checkbox::new(&mut hv, RichText::new(label).size(14.0)))
                        .changed()
                    {
                        *act = Some(Ui2::SetHv(hv));
                    }
                });
                ui.add_space(14.0);
                ui.label(small(t("s.tip.head")).strong());
                for k in ["s.tip1", "s.tip2", "s.tip3"] {
                    ui.label(small(format!("• {}", t(k))));
                }
            });

            ui.add_space(16.0);

            // device list
            let w = ui.available_width();
            ui.allocate_ui_with_layout(Vec2::new(w, h), Layout::top_down(Align::Min), |ui| {
                Frame::none().fill(CARD).stroke(Stroke::new(1.0_f32, BORDER)).rounding(Rounding::same(12.0)).show(ui, |ui| {
                    ui.set_min_size(Vec2::new(w - 2.0, h - 2.0));
                    let all = &s.devices;
                    let shared_n = all.iter().filter(|d| d.state != DevState::NotShared).count();
                    Frame::none().inner_margin(Margin::symmetric(18.0, 12.0)).show(ui, |ui| {
                        ui.horizontal(|ui| {
                            ui.label(bold(t("s.devices"), 16.0));
                            ui.label(small(tf("s.count", &[&all.len(), &shared_n])));
                            ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                                Frame::none().fill(GRAY_BG).rounding(Rounding::same(8.0)).inner_margin(Margin::same(3.0)).show(ui, |ui| {
                                    ui.spacing_mut().item_spacing.x = 2.0;
                                    // right-to-left: add in reverse order
                                    for (f, key) in [(Filter::InUse, "s.f.inuse"), (Filter::Shared, "s.f.shared"), (Filter::All, "s.f.all")] {
                                        let on = self.filter == f;
                                        let txt = if on { bold(t(key), 13.0) } else { RichText::new(t(key)).size(13.0).color(GRAY) };
                                        let b = egui::Button::new(txt)
                                            .fill(if on { CARD } else { GRAY_BG })
                                            .stroke(Stroke::NONE)
                                            .rounding(Rounding::same(6.0))
                                            .min_size(Vec2::new(64.0, 26.0));
                                        if ui.add(b).clicked() {
                                            *act = Some(Ui2::Filter(f));
                                        }
                                    }
                                });
                            });
                        });
                    });
                    Self::row_sep(ui);

                    let list: Vec<&server::Device> = all
                        .iter()
                        .filter(|d| match self.filter {
                            Filter::All => true,
                            Filter::Shared => d.state != DevState::NotShared,
                            Filter::InUse => d.state == DevState::InUse,
                        })
                        .collect();
                    let footer_h = 40.0;
                    let list_h = (ui.available_height() - footer_h - 6.0).max(80.0);
                    ScrollArea::vertical().id_salt("devices").max_height(list_h).min_scrolled_height(list_h).auto_shrink([false, false]).show(
                        ui,
                        |ui| {
                            if list.is_empty() {
                                ui.add_space(50.0);
                                ui.vertical_centered(|ui| {
                                    ui.label(small(if all.is_empty() { t("s.empty.none") } else { t("s.empty.filter") }))
                                });
                            }
                            for d in list {
                                self.device_row(ui, d, busy, act);
                            }
                        },
                    );
                    Self::row_sep(ui);
                    Frame::none().inner_margin(Margin::symmetric(18.0, 11.0)).show(ui, |ui| {
                        ui.set_width(ui.available_width());
                        ui.label(small(t("s.footer")));
                    });
                });
            });
        });
    }

    fn device_row(&self, ui: &mut Ui, d: &server::Device, busy: bool, act: &mut Option<Ui2>) {
        let (ifg, ibg, row_bg) = match d.state {
            DevState::InUse => (BLUE, BLUE_BG, ROW_HI),
            DevState::Shared | DevState::Forced => (GREEN, GREEN_BG, CARD),
            DevState::NotShared => (GRAY, GRAY_BG, CARD),
        };
        Frame::none().fill(row_bg).outer_margin(Margin::symmetric(1.0, 0.0)).inner_margin(Margin::symmetric(15.0, 10.0)).show(ui, |ui| {
            ui.set_width(ui.available_width());
            ui.horizontal(|ui| {
                self.icon_box(ui, &d.desc, ifg, ibg);
                ui.add_space(6.0);
                let right_w = 330.0;
                let name_w = (ui.available_width() - right_w).max(120.0);
                ui.allocate_ui_with_layout(Vec2::new(name_w, 40.0), Layout::top_down(Align::Min), |ui| {
                    ui.add(Label::new(bold(&d.desc, 14.0)).truncate());
                    ui.label(small(format!("BUSID {}", d.busid)));
                });
                ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                    ui.menu_button(RichText::new("⋯").size(18.0).color(GRAY), |ui| {
                        if ui.add_enabled(!busy, egui::Button::new(t("s.more.force"))).clicked() {
                            *act = Some(Ui2::Ask(tf("s.force.confirm", &[&d.busid]), Action::ForceShare(d.busid.clone())));
                            ui.close_menu();
                        }
                        if ui.button(t("s.more.copy")).clicked() {
                            *act = Some(Ui2::Copy(d.busid.clone()));
                            ui.close_menu();
                        }
                    });
                    ui.add_space(4.0);
                    match d.state {
                        DevState::InUse => {
                            if secondary(ui, &t("s.btn.disconnect"), 104.0, !busy) {
                                *act = Some(Ui2::Unbind(d.busid.clone()));
                            }
                        }
                        DevState::Shared | DevState::Forced => {
                            if secondary(ui, &t("s.btn.unshare"), 104.0, !busy) {
                                *act = Some(Ui2::Unbind(d.busid.clone()));
                            }
                        }
                        DevState::NotShared => {
                            if primary(ui, &t("s.btn.share"), 104.0, !busy) {
                                *act = Some(Ui2::Bind(d.busid.clone()));
                            }
                        }
                    }
                    ui.add_space(8.0);
                    ui.vertical(|ui| {
                        ui.with_layout(Layout::top_down(Align::Max), |ui| {
                            match d.state {
                                DevState::InUse => pill(ui, &t("s.st.inuse"), BLUE, BLUE_BG),
                                DevState::Shared => pill(ui, &t("s.st.shared"), GREEN, GREEN_BG),
                                DevState::Forced => pill(ui, &t("s.st.forced"), GREEN, GREEN_BG),
                                DevState::NotShared => pill(ui, &t("s.st.none"), GRAY, GRAY_BG),
                            }
                            if !d.client.is_empty() {
                                ui.label(RichText::new(&d.client).font(FontId::monospace(12.0)).color(MUTED));
                            }
                        });
                    });
                });
            });
        });
        Self::row_sep(ui);
    }

    // ---------- client page ----------

    fn client_page(&mut self, ui: &mut Ui, act: &mut Option<Ui2>) {
        let Some(c) = self.client.clone() else {
            Self::loading(ui);
            return;
        };
        if !c.installed {
            self.setup_card(ui, &t("c.setup.title"), &t("c.setup.body"), Ui2::InstallClient, act);
            return;
        }
        let busy = self.busy > 0;

        ui.horizontal(|ui| {
            ui.label(bold(t("c.title"), 22.0));
            ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                Frame::none()
                    .fill(CARD)
                    .stroke(Stroke::new(1.0_f32, BTN_BORDER))
                    .rounding(Rounding::same(8.0))
                    .inner_margin(Margin::symmetric(12.0, 6.0))
                    .show(ui, |ui| {
                        let mut on = c.autoconnect;
                        if ui.add_enabled(!busy, egui::Checkbox::new(&mut on, RichText::new(t("c.auto")).size(14.0))).changed() {
                            *act = Some(Ui2::SetAuto(on));
                        }
                    });
            });
        });
        ui.add_space(14.0);

        // server bar
        card(ui, |ui| {
            ui.set_width(ui.available_width());
            ui.horizontal(|ui| {
                ui.label(bold(t("c.server"), 14.5));
                ui.add_space(6.0);
                let edit_w = (ui.available_width() - 320.0).max(200.0);
                let resp = ui.add(
                    TextEdit::singleline(&mut self.server_input)
                        .hint_text(t("c.server.hint"))
                        .font(FontId::monospace(15.0))
                        .desired_width(edit_w)
                        .margin(Margin::symmetric(8.0, 7.0)),
                );
                if resp.lost_focus() && ui.input(|i| i.key_pressed(egui::Key::Enter)) {
                    *act = Some(Ui2::Connect);
                }
                if primary(ui, &t("c.connect"), 96.0, !busy) {
                    *act = Some(Ui2::Connect);
                }
                ui.add_space(8.0);
                if self.remote_checking {
                    pill(ui, &t("c.conn.checking"), GRAY, GRAY_BG);
                } else {
                    match self.remote.as_ref().map(|r| &r.reach) {
                        Some(Reach::Up) => pill(ui, &t("c.conn.up"), GREEN, GREEN_BG),
                        Some(Reach::Down) => pill(ui, &t("c.conn.down"), RED, RED_BG),
                        _ => pill(ui, &t("c.conn.unset"), GRAY, GRAY_BG),
                    }
                }
            });
        });
        ui.add_space(14.0);

        let h = ui.available_height() - 8.0;
        let total_w = ui.available_width();
        let left_w = ((total_w - 16.0) * 0.56).floor();
        let right_w = total_w - 16.0 - left_w;
        ui.horizontal_top(|ui| {
            // left: devices on the server
            ui.allocate_ui_with_layout(Vec2::new(left_w, h), Layout::top_down(Align::Min), |ui| {
                Frame::none().fill(CARD).stroke(Stroke::new(1.0_f32, BORDER)).rounding(Rounding::same(12.0)).show(ui, |ui| {
                    ui.set_min_size(Vec2::new(left_w - 2.0, h - 2.0));
                    let devices = self.remote.as_ref().map(|r| r.devices.clone()).unwrap_or_default();
                    Frame::none().inner_margin(Margin::symmetric(18.0, 12.0)).show(ui, |ui| {
                        ui.horizontal(|ui| {
                            ui.label(bold(t("c.remote.head"), 16.0));
                            if matches!(self.remote.as_ref().map(|r| &r.reach), Some(Reach::Up)) {
                                ui.label(small(tf("c.remote.count", &[&devices.len()])));
                            }
                            ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                                let txt = self.icon_text('\u{E72C}', "⟳", 15.0, TEXT);
                                let b = egui::Button::new(txt).fill(CARD).stroke(Stroke::new(1.0_f32, BTN_BORDER)).rounding(Rounding::same(8.0)).min_size(Vec2::new(34.0, 32.0));
                                if ui.add_enabled(!busy, b).clicked() {
                                    *act = Some(Ui2::RefreshClient);
                                }
                            });
                        });
                    });
                    Self::row_sep(ui);
                    let list_h = (ui.available_height() - 46.0).max(80.0);
                    ScrollArea::vertical().id_salt("remote").max_height(list_h).min_scrolled_height(list_h).auto_shrink([false, false]).show(ui, |ui| {
                        let empty = match self.remote.as_ref().map(|r| &r.reach) {
                            None | Some(Reach::Unset) => Some(t("c.empty.unset")),
                            Some(Reach::Down) => Some(tf("c.empty.down", &[&self.cfg.server])),
                            Some(Reach::Up) if devices.is_empty() => Some(t("c.empty.none")),
                            _ => None,
                        };
                        if let Some(e) = empty {
                            ui.add_space(50.0);
                            ui.vertical_centered(|ui| ui.label(small(e)));
                        }
                        for d in &devices {
                            Frame::none().inner_margin(Margin::symmetric(16.0, 10.0)).show(ui, |ui| {
                                ui.set_width(ui.available_width());
                                ui.horizontal(|ui| {
                                    self.icon_box(ui, &d.desc, GRAY, GRAY_BG);
                                    ui.add_space(6.0);
                                    let name_w = (ui.available_width() - 110.0).max(100.0);
                                    ui.allocate_ui_with_layout(Vec2::new(name_w, 40.0), Layout::top_down(Align::Min), |ui| {
                                        ui.add(Label::new(bold(&d.desc, 14.0)).truncate());
                                        ui.label(small(format!("BUSID {}", d.busid)));
                                    });
                                    ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                                        if primary(ui, &t("c.attach"), 92.0, !busy) {
                                            *act = Some(Ui2::Attach(d.busid.clone()));
                                        }
                                    });
                                });
                            });
                            Self::row_sep(ui);
                        }
                    });
                    Self::row_sep(ui);
                    Frame::none().inner_margin(Margin::symmetric(18.0, 11.0)).show(ui, |ui| {
                        ui.set_width(ui.available_width());
                        ui.label(small(t("c.remote.footer")));
                    });
                });
            });

            ui.add_space(16.0);

            // right: attached on this PC
            ui.allocate_ui_with_layout(Vec2::new(right_w, h), Layout::top_down(Align::Min), |ui| {
                Frame::none().fill(CARD).stroke(Stroke::new(1.0_f32, BORDER)).rounding(Rounding::same(12.0)).show(ui, |ui| {
                    ui.set_min_size(Vec2::new(right_w - 2.0, h - 2.0));
                    Frame::none().inner_margin(Margin::symmetric(18.0, 12.0)).show(ui, |ui| {
                        ui.horizontal(|ui| {
                            ui.label(bold(t("c.mine.head"), 16.0));
                            ui.label(small(tf("c.mine.count", &[&c.attached.len()])));
                            ui.add_space(0.0);
                            ui.allocate_space(Vec2::new(0.0, 32.0));
                        });
                    });
                    Self::row_sep(ui);
                    let bottom_h = 150.0;
                    let list_h = (ui.available_height() - bottom_h).max(80.0);
                    ScrollArea::vertical().id_salt("mine").max_height(list_h).min_scrolled_height(list_h).auto_shrink([false, false]).show(ui, |ui| {
                        if c.attached.is_empty() {
                            ui.add_space(50.0);
                            ui.vertical_centered(|ui| ui.label(small(t("c.empty.mine"))));
                        }
                        for a in &c.attached {
                            Frame::none().fill(ROW_HI).outer_margin(Margin::symmetric(1.0, 0.0)).inner_margin(Margin::symmetric(15.0, 10.0)).show(ui, |ui| {
                                ui.set_width(ui.available_width());
                                ui.horizontal(|ui| {
                                    self.icon_box(ui, &a.desc, BLUE, BLUE_BG);
                                    ui.add_space(6.0);
                                    let name_w = (ui.available_width() - 112.0).max(100.0);
                                    ui.allocate_ui_with_layout(Vec2::new(name_w, 40.0), Layout::top_down(Align::Min), |ui| {
                                        let desc = if a.desc.is_empty() { tf("c.port", &[&a.port]) } else { a.desc.clone() };
                                        ui.add(Label::new(bold(desc, 14.0)).truncate());
                                        let from = if a.server.is_empty() { String::new() } else { tf("c.from", &[&a.server]) };
                                        ui.add(Label::new(small(format!("BUSID {}{}", a.busid, from))).truncate());
                                    });
                                    ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                                        if secondary(ui, &t("c.detach"), 100.0, !busy) {
                                            *act = Some(Ui2::Detach(a.port.clone()));
                                        }
                                    });
                                });
                                if !a.busid.is_empty() {
                                    ui.horizontal(|ui| {
                                        ui.add_space(48.0);
                                        let mut on = self.cfg.devices.contains(&a.busid);
                                        if ui.checkbox(&mut on, RichText::new(t("c.remember")).size(13.0).color(GRAY)).changed() {
                                            *act = Some(Ui2::Remember(a.busid.clone(), on));
                                        }
                                    });
                                }
                            });
                            Self::row_sep(ui);
                        }
                    });
                    Self::row_sep(ui);
                    Frame::none().inner_margin(Margin::symmetric(18.0, 12.0)).show(ui, |ui| {
                        ui.set_width(ui.available_width());
                        let list = if self.cfg.devices.is_empty() { t("c.none") } else { self.cfg.devices.join(&t("c.sep")) };
                        ui.label(small(tf("c.remembered", &[&list])));
                        ui.add_space(6.0);
                        let full = ui.available_width();
                        let b = egui::Button::new(bold(t("c.reconnect"), 15.0).color(Color32::WHITE))
                            .fill(ACCENT)
                            .rounding(Rounding::same(10.0))
                            .min_size(Vec2::new(full, 42.0));
                        if ui.add_enabled_ui(!busy && !self.cfg.devices.is_empty(), |ui| ui.add_sized([full, 42.0], b)).inner.clicked() {
                            *act = Some(Ui2::Reconnect);
                        }
                        ui.add_space(6.0);
                        if secondary(ui, &t("c.detachAll"), full, !busy && !c.attached.is_empty()) {
                            *act = Some(Ui2::DetachAll);
                        }
                    });
                });
            });
        });
    }

    // ---------- dialogs ----------

    fn dialogs(&mut self, ctx: &egui::Context) {
        let Some(d) = self.dialog.take() else { return };
        let mut keep = true;
        let mut then: Option<Box<dyn FnOnce(&mut App)>> = None;

        // dim the window behind the dialog
        let screen = ctx.screen_rect();
        egui::Area::new(egui::Id::new("dim"))
            .order(egui::Order::Middle)
            .fixed_pos(screen.min)
            .interactable(true)
            .show(ctx, |ui| {
                let (rect, _) = ui.allocate_exact_size(screen.size(), Sense::click());
                ui.painter().rect_filled(rect, 0.0, Color32::from_black_alpha(70));
            });

        let busy = self.busy > 0;
        egui::Window::new("dialog")
            .title_bar(false)
            .collapsible(false)
            .resizable(false)
            .order(egui::Order::Foreground)
            .anchor(Align2::CENTER_CENTER, Vec2::ZERO)
            .frame(Frame::window(&ctx.style()).fill(CARD).rounding(Rounding::same(12.0)).inner_margin(Margin::same(22.0)))
            .show(ctx, |ui| {
                ui.set_width(440.0);
                match &d {
                    Dialog::Info(text) | Dialog::Error(text) => {
                        let color = if matches!(d, Dialog::Error(_)) { RED } else { TEXT };
                        ScrollArea::vertical().max_height(320.0).show(ui, |ui| {
                            ui.label(RichText::new(text).size(14.5).color(color));
                        });
                        ui.add_space(16.0);
                        ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                            if primary(ui, &t("g.ok"), 96.0, true) {
                                keep = false;
                            }
                        });
                    }
                    Dialog::Confirm { text, action } => {
                        ui.label(RichText::new(text).size(14.5).color(TEXT));
                        ui.add_space(16.0);
                        ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                            if primary(ui, &t("g.yes"), 96.0, !busy) {
                                keep = false;
                                let a = action.clone();
                                then = Some(Box::new(move |app: &mut App| app.confirm(a)));
                            }
                            if secondary(ui, &t("g.no"), 96.0, true) {
                                keep = false;
                            }
                        });
                    }
                    Dialog::InstallServer { hv, private } => {
                        let (mut hv, mut private) = (*hv, *private);
                        let net = self.server.as_ref().map(|s| s.net.clone()).unwrap_or_default();
                        ui.label(bold(t("s.inst.title"), 18.0));
                        ui.add_space(10.0);
                        ui.label(RichText::new(t("s.setup.body")).size(13.5).color(MUTED));
                        ui.add_space(10.0);
                        if net.hyperv {
                            ui.checkbox(&mut hv, RichText::new(t("s.inst.hv")).size(14.0));
                        }
                        if !net.public_networks.is_empty() {
                            ui.add_space(6.0);
                            ui.checkbox(&mut private, RichText::new(t("s.inst.private")).size(14.0));
                            for n in &net.public_networks {
                                ui.label(small(format!("      • {}", n)));
                            }
                            ui.label(small(format!("      {}", t("s.inst.privateNote"))));
                        }
                        ui.add_space(16.0);
                        ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                            if primary(ui, &t("g.install"), 110.0, !busy) {
                                keep = false;
                                let (h, p) = (hv && net.hyperv, private && !net.public_networks.is_empty());
                                then = Some(Box::new(move |app: &mut App| {
                                    app.spawn(
                                        move || Msg::Setup { tab: Tab::Server, uninstall: false, code: setup::run(Side::Server, false, h, p) },
                                        true,
                                    )
                                }));
                            }
                            if secondary(ui, &t("g.cancel"), 96.0, true) {
                                keep = false;
                            }
                        });
                        if keep {
                            self.dialog = Some(Dialog::InstallServer { hv, private });
                            return;
                        }
                    }
                    Dialog::Update(r) => {
                        ui.label(RichText::new(tf("g.upd.confirm", &[&update::VERSION, &r.version])).size(14.5).color(TEXT));
                        if !r.notes.trim().is_empty() {
                            ui.add_space(10.0);
                            ui.label(bold(t("g.upd.notes"), 13.5));
                            Frame::none().fill(SOFT).rounding(Rounding::same(8.0)).inner_margin(Margin::same(10.0)).show(ui, |ui| {
                                ScrollArea::vertical().max_height(180.0).show(ui, |ui| {
                                    ui.set_width(ui.available_width());
                                    ui.label(RichText::new(r.notes.trim()).size(13.0).color(MUTED));
                                });
                            });
                        }
                        ui.add_space(16.0);
                        let can_auto = r.exe_url.is_some() && r.sums_url.is_some();
                        if !can_auto {
                            ui.label(small(tf("g.upd.noExe", &[&r.version])));
                            ui.add_space(8.0);
                        }
                        ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                            if can_auto {
                                if primary(ui, &tf("g.upd.badge", &[&r.version]), 180.0, !busy) {
                                    keep = false;
                                    let rel = r.clone();
                                    then = Some(Box::new(move |app: &mut App| app.spawn(move || Msg::UpdateApplied(update::apply(&rel)), true)));
                                }
                            } else if primary(ui, &t("g.menu.github"), 180.0, true) {
                                keep = false;
                                let page = r.page.clone();
                                then = Some(Box::new(move |_app: &mut App| sys::open_url(&page)));
                            }
                            if secondary(ui, &t("g.cancel"), 96.0, true) {
                                keep = false;
                            }
                        });
                    }
                }
            });

        if keep && self.dialog.is_none() {
            self.dialog = Some(d);
        }
        if let Some(f) = then {
            f(self);
        }
    }
}

// ---------- fonts & style ----------

fn read_font(names: &[&str]) -> Option<(Vec<u8>, u32)> {
    let dir = std::path::PathBuf::from(std::env::var("WINDIR").unwrap_or_else(|_| "C:\\Windows".into())).join("Fonts");
    for n in names {
        // "file.ttc#1" selects face 1 of a collection
        let (file, index) = match n.split_once('#') {
            Some((f, i)) => (f, i.parse().unwrap_or(0)),
            None => (*n, 0),
        };
        let path = if file.starts_with('/') { std::path::PathBuf::from(file) } else { dir.join(file) };
        if let Ok(b) = std::fs::read(path) {
            return Some((b, index));
        }
    }
    None
}

fn add_font(fonts: &mut FontDefinitions, key: &str, data: (Vec<u8>, u32)) {
    let mut fd = FontData::from_owned(data.0);
    fd.index = data.1;
    fonts.font_data.insert(key.to_string(), fd);
}

/// Windows fonts: Microsoft JhengHei UI for Chinese, Segoe UI for English (with JhengHei as fallback
/// so Chinese device names still show), Segoe MDL2 / Fluent icons for symbols.
/// Returns whether an icon font was found.
fn setup_fonts(ctx: &egui::Context) -> bool {
    let mut fonts = FontDefinitions::default();
    let zh = i18n::current() == Lang::ZhTw;
    let cjk = read_font(&["msjh.ttc#1", "msjh.ttc", "msyh.ttc#1", "msyh.ttc", "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc#3"]);
    let cjk_bold = read_font(&["msjhbd.ttc#1", "msjhbd.ttc", "msyhbd.ttc#1", "msyhbd.ttc", "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc#3"]);
    let latin = read_font(&["segoeui.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"]);
    let latin_bold = read_font(&["segoeuib.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]);
    let icons = read_font(&["SegoeIcons.ttf", "segmdl2.ttf"]);

    let mut regular: Vec<String> = Vec::new();
    let mut boldf: Vec<String> = Vec::new();
    if let Some(d) = cjk {
        add_font(&mut fonts, "cjk", d);
    }
    if let Some(d) = cjk_bold {
        add_font(&mut fonts, "cjk_bold", d);
    }
    if let Some(d) = latin {
        add_font(&mut fonts, "latin", d);
    }
    if let Some(d) = latin_bold {
        add_font(&mut fonts, "latin_bold", d);
    }
    let has = |f: &FontDefinitions, k: &str| f.font_data.contains_key(k);
    let order_regular: &[&str] = if zh { &["cjk", "latin"] } else { &["latin", "cjk"] };
    let order_bold: &[&str] = if zh { &["cjk_bold", "cjk", "latin_bold"] } else { &["latin_bold", "cjk_bold", "latin", "cjk"] };
    for k in order_regular {
        if has(&fonts, k) {
            regular.push(k.to_string());
        }
    }
    for k in order_bold {
        if has(&fonts, k) {
            boldf.push(k.to_string());
        }
    }
    let defaults = fonts.families.get(&FontFamily::Proportional).cloned().unwrap_or_default();
    let mut prop = regular.clone();
    prop.extend(defaults.iter().cloned());
    fonts.families.insert(FontFamily::Proportional, prop.clone());
    let mut b = boldf;
    b.extend(prop.iter().cloned());
    fonts.families.insert(FontFamily::Name(BOLD_FAMILY.into()), b);
    if let Some(mono) = fonts.families.get_mut(&FontFamily::Monospace) {
        for k in regular.iter().rev() {
            mono.push(k.clone());
        }
    }
    let have_icons = icons.is_some();
    let mut icon_list = Vec::new();
    if let Some(d) = icons {
        add_font(&mut fonts, "icons", d);
        icon_list.push("icons".to_string());
    }
    icon_list.extend(prop);
    fonts.families.insert(FontFamily::Name(ICON_FAMILY.into()), icon_list);
    ctx.set_fonts(fonts);
    have_icons
}

fn setup_style(ctx: &egui::Context) {
    let mut v = egui::Visuals::light();
    v.panel_fill = BG;
    v.window_fill = CARD;
    v.override_text_color = Some(TEXT);
    v.selection.bg_fill = ACCENT;
    v.widgets.inactive.rounding = Rounding::same(8.0);
    v.widgets.inactive.bg_stroke = Stroke::new(1.0_f32, BTN_BORDER);
    v.widgets.hovered.bg_stroke = Stroke::new(1.0_f32, ACCENT);
    v.extreme_bg_color = CARD;
    v.widgets.hovered.rounding = Rounding::same(8.0);
    v.widgets.active.rounding = Rounding::same(8.0);
    v.window_rounding = Rounding::same(12.0);
    v.menu_rounding = Rounding::same(8.0);
    ctx.set_visuals(v);
    ctx.style_mut(|s| {
        s.spacing.item_spacing = Vec2::new(8.0, 6.0);
        s.spacing.button_padding = Vec2::new(12.0, 6.0);
        s.spacing.interact_size.y = 30.0;
        use egui::TextStyle::*;
        s.text_styles.insert(Body, FontId::proportional(14.5));
        s.text_styles.insert(Button, FontId::proportional(14.5));
        s.text_styles.insert(Small, FontId::proportional(12.5));
        s.text_styles.insert(Heading, FontId::proportional(22.0));
        s.text_styles.insert(Monospace, FontId::monospace(14.0));
    });
}

#[cfg(feature = "demo")]
mod demo {
    use super::*;
    use crate::client::{Attached, Remote, RemoteSnapshot};
    use crate::server::{Device, Ip, NetInfo};

    pub fn fill(app: &mut App) {
        if std::env::var("EASY2USB_TAB").as_deref() == Ok("client") {
            app.tab = Tab::Client;
        }
        let dev = |b: &str, d: &str, s: DevState, c: &str| Device { busid: b.into(), desc: d.into(), state: s, client: c.into() };
        app.server = Some(server::Snapshot {
            installed: true,
            net: NetInfo {
                ips: vec![
                    Ip { ip: "192.168.50.22".into(), alias: "Ethernet".into(), vm: false },
                    Ip { ip: "172.25.80.1".into(), alias: "vEthernet (Default Switch)".into(), vm: true },
                ],
                hyperv: true,
                hv_rule: true,
                service_running: true,
                public_networks: vec![],
            },
            devices: vec![
                dev("4-3", "USB-SERIAL CH340 (COM3)", DevState::InUse, "192.168.50.238"),
                dev("6-4", "USB Input Device", DevState::Shared, ""),
                dev("1-8", "Realtek USB Audio", DevState::NotShared, ""),
                dev("6-3", "Realtek USB FE Family Controller", DevState::NotShared, ""),
                dev("1-14", "Intel(R) Wireless Bluetooth(R)", DevState::NotShared, ""),
                dev("1-2", "AURA LED Controller", DevState::NotShared, ""),
            ],
        });
        app.client = Some(client::Snapshot {
            installed: true,
            attached: vec![Attached { port: "1".into(), busid: "4-3".into(), server: "DESKTOP-12900".into(), desc: "USB-SERIAL CH340 (COM3)".into() }],
            autoconnect: true,
        });
        app.cfg.server = "DESKTOP-12900".into();
        app.cfg.devices = vec!["4-3".into(), "6-4".into()];
        app.server_input = app.cfg.server.clone();
        app.remote = Some(RemoteSnapshot {
            server: "DESKTOP-12900".into(),
            reach: Reach::Up,
            devices: vec![
                Remote { busid: "6-4".into(), desc: "USB Input Device".into() },
                Remote { busid: "1-8".into(), desc: "Realtek USB Audio".into() },
            ],
        });
    }
}
