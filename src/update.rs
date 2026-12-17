//! Online update from GitHub Releases.
//! A release carries `Easy2USB.exe` and `SHA256SUMS.txt`; the running exe is
//! renamed to `*.old`, replaced, and the new one is started.

use sha2::{Digest, Sha256};
use std::io::Read;
use std::time::Duration;

pub const REPO_OWNER: &str = "RigaTW";
pub const REPO_NAME: &str = "Easy2USB";
pub const VERSION: &str = env!("CARGO_PKG_VERSION");
const EXE_ASSET: &str = "Easy2USB.exe";
const SUMS_ASSET: &str = "SHA256SUMS.txt";

pub fn repo_url() -> String {
    format!("https://github.com/{}/{}", REPO_OWNER, REPO_NAME)
}

#[derive(Debug, Clone)]
pub struct Release {
    pub version: String,
    pub notes: String,
    pub page: String,
    pub exe_url: Option<String>,
    pub sums_url: Option<String>,
}

fn agent() -> ureq::Agent {
    ureq::AgentBuilder::new()
        .timeout_connect(Duration::from_secs(10))
        .timeout(Duration::from_secs(120))
        .user_agent(&format!("Easy2USB/{}", VERSION))
        .build()
}

pub fn latest() -> Result<Release, String> {
    let url = format!("https://api.github.com/repos/{}/{}/releases/latest", REPO_OWNER, REPO_NAME);
    let v: serde_json::Value = agent()
        .get(&url)
        .set("Accept", "application/vnd.github+json")
        .call()
        .map_err(|e| e.to_string())?
        .into_json()
        .map_err(|e| e.to_string())?;
    let tag = v["tag_name"].as_str().unwrap_or("").trim_start_matches(['v', 'V']).to_string();
    let asset = |name: &str| -> Option<String> {
        v["assets"].as_array()?.iter().find(|a| a["name"].as_str() == Some(name))?["browser_download_url"]
            .as_str()
            .map(|s| s.to_string())
    };
    Ok(Release {
        version: tag,
        notes: v["body"].as_str().unwrap_or("").to_string(),
        page: v["html_url"].as_str().unwrap_or("").to_string(),
        exe_url: asset(EXE_ASSET),
        sums_url: asset(SUMS_ASSET),
    })
}

fn parse_ver(s: &str) -> Vec<u64> {
    s.split(|c: char| c == '.' || c == '-').map(|p| p.parse::<u64>().unwrap_or(0)).collect()
}

pub fn is_newer(remote: &str, local: &str) -> bool {
    let (a, b) = (parse_ver(remote), parse_ver(local));
    for i in 0..a.len().max(b.len()) {
        let (x, y) = (*a.get(i).unwrap_or(&0), *b.get(i).unwrap_or(&0));
        if x != y {
            return x > y;
        }
    }
    false
}

/// Newer release, if any.
pub fn check() -> Result<Option<Release>, String> {
    let r = latest()?;
    Ok(if is_newer(&r.version, VERSION) { Some(r) } else { None })
}

fn download(url: &str, limit: u64) -> Result<Vec<u8>, String> {
    let resp = agent().get(url).call().map_err(|e| e.to_string())?;
    let mut buf = Vec::new();
    resp.into_reader().take(limit).read_to_end(&mut buf).map_err(|e| e.to_string())?;
    Ok(buf)
}

fn hex(bytes: &[u8]) -> String {
    bytes.iter().map(|b| format!("{:02x}", b)).collect()
}

/// Download, verify, replace the running exe and start the new one.
/// On success the caller should exit right away.
pub fn apply(r: &Release) -> Result<(), String> {
    let exe_url = r.exe_url.as_ref().ok_or("no Easy2USB.exe in this release")?;
    let sums_url = r.sums_url.as_ref().ok_or("no SHA256SUMS.txt in this release")?;
    let sums = String::from_utf8_lossy(&download(sums_url, 64 * 1024)?).to_string();
    let expected = sums
        .lines()
        .find(|l| l.contains(EXE_ASSET))
        .and_then(|l| l.split_whitespace().next())
        .map(|h| h.to_ascii_lowercase())
        .ok_or("SHA256SUMS.txt has no entry for Easy2USB.exe")?;
    let data = download(exe_url, 200 * 1024 * 1024)?;
    let actual = hex(&Sha256::digest(&data));
    if actual != expected {
        return Err("SHA256 mismatch — the download was not installed.".into());
    }

    let cur = std::env::current_exe().map_err(|e| e.to_string())?;
    let old = cur.with_extension("exe.old");
    let _ = std::fs::remove_file(&old);
    std::fs::rename(&cur, &old).map_err(|e| e.to_string())?;
    if let Err(e) = std::fs::write(&cur, &data) {
        let _ = std::fs::rename(&old, &cur);
        return Err(e.to_string());
    }
    std::process::Command::new(&cur).spawn().map_err(|e| {
        let _ = std::fs::remove_file(&cur);
        let _ = std::fs::rename(&old, &cur);
        e.to_string()
    })?;
    Ok(())
}

/// Remove the previous exe left behind by an update.
pub fn cleanup_old() {
    if let Ok(cur) = std::env::current_exe() {
        let old = cur.with_extension("exe.old");
        for _ in 0..10 {
            if !old.exists() || std::fs::remove_file(&old).is_ok() {
                break;
            }
            std::thread::sleep(Duration::from_millis(300));
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn versions() {
        assert!(is_newer("2.0.1", "2.0.0"));
        assert!(is_newer("2.1.0", "2.0.9"));
        assert!(!is_newer("2.0.0", "2.0.0"));
        assert!(!is_newer("1.9.9", "2.0.0"));
        assert!(is_newer("10.0.0", "9.9.9"));
    }
}
