//! Server side: share this PC's USB devices with usbipd-win.

use crate::sys;
use serde_json::Value;
use std::path::PathBuf;

#[allow(dead_code)] // used by the setup script
pub const FW_RULE: &str = "Easy2USB (TCP 3240)";
pub const FW_RULE_VM: &str = "Easy2USB Hyper-V (TCP 3240)";

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum DevState {
    NotShared,
    Shared,
    Forced,
    InUse,
}

#[derive(Debug, Clone)]
pub struct Device {
    pub busid: String,
    pub desc: String,
    pub state: DevState,
    pub client: String,
}

#[derive(Debug, Clone)]
pub struct Ip {
    pub ip: String,
    pub alias: String,
    pub vm: bool,
}

#[derive(Debug, Clone, Default)]
pub struct NetInfo {
    pub ips: Vec<Ip>,
    pub hyperv: bool,
    pub hv_rule: bool,
    pub service_running: bool,
    pub public_networks: Vec<String>,
}

#[derive(Debug, Clone, Default)]
pub struct Snapshot {
    pub installed: bool,
    pub net: NetInfo,
    pub devices: Vec<Device>,
}

pub fn usbipd_exe() -> Option<PathBuf> {
    sys::find_program("usbipd-win\\usbipd.exe", "usbipd.exe")
}

/// PowerShell that finds the host side of Hyper-V internal switches (incl. Default Switch).
const VM_ADAPTERS_PS: &str = r#"
$vm=@()
if (Get-Command Get-VMSwitch -ErrorAction SilentlyContinue) {
  try { $vm=@(Get-VMSwitch -ErrorAction Stop | Where-Object { $_.SwitchType -eq 'Internal' } | ForEach-Object { "vEthernet ($($_.Name))" }) } catch {}
}
if (-not $vm.Count) { $vm=@('vEthernet (Default Switch)') }
$vm=@($vm | Where-Object { Get-NetAdapter -Name $_ -ErrorAction SilentlyContinue })
"#;

pub fn net_info() -> NetInfo {
    let script = format!(
        r#"{vm}
$ips=@(Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
  Where-Object {{ $_.IPAddress -notmatch '^(127\.|169\.254\.)' -and $_.InterfaceAlias -notmatch 'Loopback|WSL' }} |
  ForEach-Object {{ [pscustomobject]@{{ ip=$_.IPAddress; alias=$_.InterfaceAlias; vm=($vm -contains $_.InterfaceAlias) }} }})
$svc=Get-Service usbipd -ErrorAction SilentlyContinue
[pscustomobject]@{{
  ips=$ips
  hyperv=[bool](Get-Service vmms -ErrorAction SilentlyContinue)
  hvRule=[bool](Get-NetFirewallRule -DisplayName '{rule}' -ErrorAction SilentlyContinue)
  svc=$(if ($svc) {{ [string]$svc.Status }} else {{ '' }})
  public=@(Get-NetConnectionProfile -ErrorAction SilentlyContinue | Where-Object {{ $_.NetworkCategory -eq 'Public' }} | ForEach-Object {{ [string]$_.Name }})
}} | ConvertTo-Json -Depth 4 -Compress"#,
        vm = VM_ADAPTERS_PS,
        rule = FW_RULE_VM
    );
    let o = sys::powershell(&script, 30);
    let v: Value = serde_json::from_str(o.stdout.trim()).unwrap_or(Value::Null);
    let mut info = NetInfo::default();
    if let Some(arr) = as_array(&v["ips"]) {
        for i in arr {
            info.ips.push(Ip {
                ip: str_of(&i["ip"]),
                alias: str_of(&i["alias"]),
                vm: i["vm"].as_bool().unwrap_or(false),
            });
        }
    }
    info.hyperv = v["hyperv"].as_bool().unwrap_or(false);
    info.hv_rule = v["hvRule"].as_bool().unwrap_or(false);
    info.service_running = str_of(&v["svc"]).eq_ignore_ascii_case("Running");
    if let Some(arr) = as_array(&v["public"]) {
        info.public_networks = arr.iter().map(str_of).filter(|s| !s.is_empty()).collect();
    }
    info
}

/// PowerShell's ConvertTo-Json can turn a one-item array into a plain value.
fn as_array(v: &Value) -> Option<Vec<Value>> {
    match v {
        Value::Array(a) => Some(a.clone()),
        Value::Null => None,
        other => Some(vec![other.clone()]),
    }
}

fn str_of(v: &Value) -> String {
    match v {
        Value::String(s) => s.clone(),
        Value::Null => String::new(),
        other => other.to_string(),
    }
}

pub fn devices(exe: &PathBuf) -> Vec<Device> {
    let exe_s = exe.to_string_lossy().to_string();
    let o = sys::run(&exe_s, &["state"], 15);
    if o.code == 0 {
        if let Ok(v) = serde_json::from_str::<Value>(&o.stdout) {
            if let Some(arr) = v["Devices"].as_array() {
                let mut list = Vec::new();
                for d in arr {
                    let busid = str_of(&d["BusId"]);
                    if busid.is_empty() {
                        continue;
                    }
                    let client = str_of(&d["ClientIPAddress"]);
                    let state = if !client.is_empty() {
                        DevState::InUse
                    } else if !str_of(&d["PersistedGuid"]).is_empty() {
                        if d["IsForced"].as_bool().unwrap_or(false) {
                            DevState::Forced
                        } else {
                            DevState::Shared
                        }
                    } else {
                        DevState::NotShared
                    };
                    list.push(Device { busid, desc: str_of(&d["Description"]), state, client });
                }
                return list;
            }
        }
    }
    // Older usbipd: parse the table printed by `usbipd list`.
    let o = sys::run(&exe_s, &["list"], 15);
    parse_list(&o.stdout)
}

pub fn parse_list(text: &str) -> Vec<Device> {
    let mut list = Vec::new();
    for line in text.lines() {
        let cols: Vec<&str> = line.split("  ").map(|c| c.trim()).filter(|c| !c.is_empty()).collect();
        if cols.len() < 4 || !is_busid(cols[0]) {
            continue;
        }
        let raw = cols[cols.len() - 1];
        let state = if raw.starts_with("Attached") {
            DevState::InUse
        } else if raw.starts_with("Shared") {
            DevState::Shared
        } else {
            DevState::NotShared
        };
        let desc = cols[2..cols.len() - 1].join(" ");
        list.push(Device { busid: cols[0].to_string(), desc, state, client: String::new() });
    }
    list
}

pub fn is_busid(s: &str) -> bool {
    s.contains('-') && s.chars().all(|c| c.is_ascii_digit() || c == '-' || c == '.') && s.chars().next().map_or(false, |c| c.is_ascii_digit())
}

pub fn snapshot() -> Snapshot {
    let exe = usbipd_exe();
    let net = net_info();
    let devices = exe.as_ref().map(devices).unwrap_or_default();
    Snapshot { installed: exe.is_some(), net, devices }
}

pub fn bind(busid: &str, force: bool) -> sys::Output {
    let exe = usbipd_exe().map(|p| p.to_string_lossy().to_string()).unwrap_or_default();
    if force {
        sys::run(&exe, &["bind", "--busid", busid, "--force"], 30)
    } else {
        sys::run(&exe, &["bind", "--busid", busid], 30)
    }
}

pub fn unbind(busid: &str) -> sys::Output {
    let exe = usbipd_exe().map(|p| p.to_string_lossy().to_string()).unwrap_or_default();
    sys::run(&exe, &["unbind", "--busid", busid], 30)
}

pub fn restart_service() -> sys::Output {
    sys::powershell("Restart-Service usbipd -ErrorAction Stop", 30)
}

/// Returns false when no Hyper-V internal switch exists.
pub fn set_hyperv_rule(on: bool) -> bool {
    if !on {
        sys::powershell(&format!("Remove-NetFirewallRule -DisplayName '{}' -ErrorAction SilentlyContinue", FW_RULE_VM), 30);
        return true;
    }
    let script = format!(
        r#"{vm}
Remove-NetFirewallRule -DisplayName '{rule}' -ErrorAction SilentlyContinue
if (-not $vm.Count) {{ 'NOSWITCH'; exit }}
New-NetFirewallRule -DisplayName '{rule}' -Direction Inbound -Protocol TCP -LocalPort 3240 -Action Allow -Profile Any -InterfaceAlias $vm -RemoteAddress LocalSubnet | Out-Null
'OK'"#,
        vm = VM_ADAPTERS_PS,
        rule = FW_RULE_VM
    );
    let o = sys::powershell(&script, 30);
    o.stdout.contains("OK")
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn list_table() {
        let t = "Connected:\nBUSID  VID:PID    DEVICE                                                        STATE\n1-2    0b05:19af  AURA LED Controller, USB Input Device                         Not shared\n4-3    1a86:7523  USB-SERIAL CH340 (COM3)                                       Attached\n\nPersisted:\nGUID                                  DEVICE\n";
        let l = parse_list(t);
        assert_eq!(l.len(), 2);
        assert_eq!(l[1].busid, "4-3");
        assert_eq!(l[1].state, DevState::InUse);
        assert!(l[0].desc.starts_with("AURA"));
    }
    #[test]
    fn busid() {
        assert!(is_busid("1-14"));
        assert!(is_busid("2-1.3"));
        assert!(!is_busid("BUSID"));
        assert!(!is_busid("-1"));
    }
}
