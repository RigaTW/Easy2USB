//! Installs / uninstalls usbipd-win or usbip-win2 with the embedded setup script,
//! shown in its own console window so the user can follow the progress.

use crate::{i18n, sys};

const SCRIPT: &str = include_str!("../installer/setup.ps1");

pub enum Side {
    Server,
    Client,
}

pub fn run(side: Side, uninstall: bool, allow_hyperv: bool, set_private: bool) -> i32 {
    let dir = std::env::temp_dir().join("Easy2USB");
    let _ = std::fs::create_dir_all(&dir);
    let path = dir.join("setup.ps1");
    // Windows PowerShell 5.1 needs a BOM to read the Chinese text as UTF-8.
    let mut bytes = vec![0xEF, 0xBB, 0xBF];
    bytes.extend_from_slice(SCRIPT.trim_start_matches('\u{feff}').as_bytes());
    if std::fs::write(&path, bytes).is_err() {
        return -1;
    }
    let mut args: Vec<String> = vec![
        "-NoProfile".into(),
        "-ExecutionPolicy".into(),
        "Bypass".into(),
        "-File".into(),
        path.to_string_lossy().to_string(),
        "-Side".into(),
        match side {
            Side::Server => "server".into(),
            Side::Client => "client".into(),
        },
        "-Lang".into(),
        i18n::current().code().into(),
    ];
    if uninstall {
        args.push("-Uninstall".into());
    }
    if allow_hyperv {
        args.push("-AllowHyperV".into());
    }
    if set_private {
        args.push("-SetPrivate".into());
    }
    sys::run_visible_wait("powershell.exe", &args)
}
