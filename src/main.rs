// No console window for the GUI app on Windows.
#![cfg_attr(windows, windows_subsystem = "windows")]

mod app;
mod client;
mod i18n;
mod server;
mod setup;
mod sys;
mod update;

fn main() {
    i18n::set_current(i18n::resolve(i18n::load_lang_setting()));
    #[cfg(feature = "demo")]
    match std::env::var("EASY2USB_LANG").as_deref() {
        Ok("en") => i18n::set_current(i18n::Lang::En),
        Ok("zh-TW") => i18n::set_current(i18n::Lang::ZhTw),
        _ => {}
    }

    // Started by the sign-in scheduled task: attach remembered devices, no window.
    if std::env::args().any(|a| a == "--autoconnect") {
        client::run_autoconnect();
        return;
    }

    update::cleanup_old();
    app::run();
}
