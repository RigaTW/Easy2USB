//! Client side: attach USB devices shared by another PC with usbip-win2.

use crate::server::is_busid;
use crate::sys;
use serde::{Deserialize, Serialize};
use std::net::{TcpStream, ToSocketAddrs};
use std::path::PathBuf;
use std::time::Duration;

pub const AUTO_TASK: &str = "Easy2USB AutoConnect";

#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct Config {
    #[serde(rename = "Server", default)]
    pub server: String,
    #[serde(rename = "Devices", default)]
    pub devices: Vec<String>,
}

fn cfg_path() -> PathBuf {
    sys::app_data_dir().join("client.json")
}

impl Config {
    pub fn load() -> Config {
        std::fs::read_to_string(cfg_path())
            .ok()
            .and_then(|s| serde_json::from_str(s.trim_start_matches('\u{feff}')).ok())
            .unwrap_or_default()
    }
    pub fn save(&self) {
        let _ = std::fs::create_dir_all(sys::app_data_dir());
        if let Ok(s) = serde_json::to_string_pretty(self) {
            let _ = std::fs::write(cfg_path(), s);
        }
    }
    pub fn remember(&mut self, busid: &str, on: bool) {
        self.devices.retain(|d| d != busid);
        if on {
            self.devices.push(busid.to_string());
        }
    }
}

#[derive(Debug, Clone)]
pub struct Remote {
    pub busid: String,
    pub desc: String,
}

#[derive(Debug, Clone)]
pub struct Attached {
    pub port: String,
    pub busid: String,
    pub server: String,
    pub desc: String,
}

#[derive(Debug, Clone, Default)]
pub struct Snapshot {
    pub installed: bool,
    pub attached: Vec<Attached>,
    pub autoconnect: bool,
}

#[derive(Debug, Clone, PartialEq)]
pub enum Reach {
    Unset,
    Down,
    Up,
}

#[derive(Debug, Clone)]
pub struct RemoteSnapshot {
    #[allow(dead_code)]
    pub server: String,
    pub reach: Reach,
    pub devices: Vec<Remote>,
}

pub fn usbip_exe() -> Option<PathBuf> {
    sys::find_program("USBip\\usbip.exe", "usbip.exe")
}

fn exe_s() -> String {
    usbip_exe().map(|p| p.to_string_lossy().to_string()).unwrap_or_default()
}

pub fn test_port(host: &str) -> bool {
    if host.trim().is_empty() {
        return false;
    }
    let addrs = match (host.trim(), 3240u16).to_socket_addrs() {
        Ok(a) => a,
        Err(_) => return false,
    };
    for a in addrs.take(3) {
        if TcpStream::connect_timeout(&a, Duration::from_secs(2)).is_ok() {
            return true;
        }
    }
    false
}

pub fn parse_remote(text: &str) -> Vec<Remote> {
    let mut v = Vec::new();
    for line in text.lines() {
        let l = line.trim();
        if let Some((a, b)) = l.split_once(':') {
            let a = a.trim();
            if is_busid(a) {
                v.push(Remote { busid: a.to_string(), desc: b.trim().to_string() });
            }
        }
    }
    v
}

pub fn parse_port(text: &str) -> Vec<Attached> {
    let mut list: Vec<Attached> = Vec::new();
    let mut cur: Option<(Attached, usize)> = None;
    for line in text.lines() {
        let l = line.trim();
        if let Some(rest) = l.strip_prefix("Port") {
            let num: String = rest.trim_start().chars().take_while(|c| c.is_ascii_digit()).collect();
            if !num.is_empty() && rest.trim_start()[num.len()..].trim_start().starts_with(':') {
                if let Some((a, _)) = cur.take() {
                    list.push(a);
                }
                let port = num.trim_start_matches('0').to_string();
                let port = if port.is_empty() { "0".into() } else { port };
                cur = Some((Attached { port, busid: String::new(), server: String::new(), desc: String::new() }, 0));
                continue;
            }
        }
        if let Some((a, n)) = cur.as_mut() {
            if l.is_empty() {
                continue;
            }
            *n += 1;
            if let Some(idx) = l.find("usbip://") {
                let url = &l[idx + 8..];
                let url = url.split_whitespace().next().unwrap_or("");
                if let Some((hostport, bus)) = url.split_once('/') {
                    let host = match hostport.rsplit_once(':') {
                        Some((h, p)) if p.chars().all(|c| c.is_ascii_digit()) => h,
                        _ => hostport,
                    };
                    a.server = host.to_string();
                    a.busid = bus.to_string();
                }
            } else if *n == 1 {
                a.desc = l.to_string();
            }
        }
    }
    if let Some((a, _)) = cur.take() {
        list.push(a);
    }
    list
}

pub fn remote_devices(host: &str) -> Vec<Remote> {
    let o = sys::run(&exe_s(), &["list", "-r", host], 15);
    parse_remote(&o.out)
}

pub fn attached() -> Vec<Attached> {
    if usbip_exe().is_none() {
        return Vec::new();
    }
    let o = sys::run(&exe_s(), &["port"], 15);
    parse_port(&o.out)
}

pub fn attach(host: &str, busid: &str) -> sys::Output {
    sys::run(&exe_s(), &["attach", "-r", host, "-b", busid], 30)
}

pub fn detach(port: &str) -> sys::Output {
    sys::run(&exe_s(), &["detach", "-p", port], 15)
}

pub fn autoconnect_enabled() -> bool {
    sys::run("schtasks.exe", &["/Query", "/TN", AUTO_TASK], 10).ok()
}

pub fn set_autoconnect(on: bool) -> Result<(), String> {
    if !on {
        sys::powershell(&format!("Unregister-ScheduledTask -TaskName '{}' -Confirm:$false -ErrorAction SilentlyContinue", AUTO_TASK), 30);
        return Ok(());
    }
    let exe = std::env::current_exe().map_err(|e| e.to_string())?;
    let script = format!(
        r#"$ErrorActionPreference='Stop'
$user="$env:USERDOMAIN\$env:USERNAME"
$act=New-ScheduledTaskAction -Execute {exe} -Argument '--autoconnect'
$trg=New-ScheduledTaskTrigger -AtLogOn -User $user
$prn=New-ScheduledTaskPrincipal -UserId $user -RunLevel Highest -LogonType Interactive
$set=New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5)
Register-ScheduledTask -TaskName '{task}' -Action $act -Trigger $trg -Principal $prn -Settings $set -Force | Out-Null
'OK'"#,
        exe = sys::ps_quote(&exe.to_string_lossy()),
        task = AUTO_TASK
    );
    let o = sys::powershell(&script, 30);
    if o.stdout.contains("OK") {
        Ok(())
    } else {
        Err(o.out)
    }
}

pub fn snapshot() -> Snapshot {
    let installed = usbip_exe().is_some();
    Snapshot {
        installed,
        attached: if installed { attached() } else { Vec::new() },
        autoconnect: autoconnect_enabled(),
    }
}

pub fn remote_snapshot(server: &str) -> RemoteSnapshot {
    let server = server.trim().to_string();
    if server.is_empty() {
        return RemoteSnapshot { server, reach: Reach::Unset, devices: Vec::new() };
    }
    if !test_port(&server) {
        return RemoteSnapshot { server, reach: Reach::Down, devices: Vec::new() };
    }
    let devices = remote_devices(&server);
    RemoteSnapshot { server, reach: Reach::Up, devices }
}

/// `Easy2USB.exe --autoconnect`: runs at sign-in without a window.
/// Waits up to two minutes for the network and the server, then attaches remembered devices.
pub fn run_autoconnect() {
    let cfg = Config::load();
    if cfg.server.is_empty() || cfg.devices.is_empty() || usbip_exe().is_none() {
        return;
    }
    for _ in 0..24 {
        if test_port(&cfg.server) {
            let have: Vec<String> = attached().into_iter().map(|a| a.busid).collect();
            let todo: Vec<&String> = cfg.devices.iter().filter(|d| !have.contains(d)).collect();
            if todo.is_empty() {
                return;
            }
            for b in todo {
                let _ = attach(&cfg.server, b);
            }
        }
        std::thread::sleep(Duration::from_secs(5));
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn remote() {
        let t = "Exportable USB devices\n======================\n - 192.168.50.22\n        1-8 : Realtek Semiconductor Corp. : unknown product (0bda:4014)\n           : USB\\VID_0BDA\n           : (Defined at Interface level) (00/00/00)\n        6-4 : unknown vendor : unknown product (046d:c52b)\n";
        let r = parse_remote(t);
        assert_eq!(r.len(), 2);
        assert_eq!(r[0].busid, "1-8");
        assert!(r[0].desc.starts_with("Realtek"));
    }
    #[test]
    fn port() {
        let t = "Imported USB devices\n====================\nPort 01: device in use at Full Speed(12Mbps)\n       QinHeng Electronics : CH340 serial converter (1a86:7523)\n       ?-? -> usbip://192.168.50.22:3240/4-3\nPort 02: device in use at High Speed(480Mbps)\n       Realtek : USB Audio (0bda:4014)\n       ?-? -> usbip://DESKTOP-12900:3240/1-8\n";
        let p = parse_port(t);
        assert_eq!(p.len(), 2);
        assert_eq!(p[0].port, "1");
        assert_eq!(p[0].busid, "4-3");
        assert_eq!(p[0].server, "192.168.50.22");
        assert!(p[0].desc.contains("CH340"));
        assert_eq!(p[1].server, "DESKTOP-12900");
    }
}
