//! mzm-shell-backend
//!
//! Small, dependency-light helper used by the mzm-shell Quickshell UI.
//! `watch` streams one JSON snapshot per second (expensive probes are cached);
//! every other sub-command performs one action and prints `{"ok":true}`.

mod extras;
mod niri_config;

use serde_json::{json, Map, Value};
use std::collections::HashMap;
use std::env;
use std::fs;
use std::io::{self, Read, Write};
use std::os::unix::fs::PermissionsExt;
use std::os::unix::process::CommandExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{mpsc, Arc, Mutex, OnceLock};
use std::thread;
use std::time::{Duration, Instant};

const VERSION: &str = env!("CARGO_PKG_VERSION");
const SLOW_EVERY: Duration = Duration::from_secs(6);

// ───────────────────────── process helpers ─────────────────────────

/// Run a command and give up (killing it) after `timeout`. Tools such as
/// `bluetoothctl` or `nmcli` can block forever when their daemon is missing;
/// the shell must never hang because of that.
fn run_timeout(program: &str, args: &[&str], timeout: Duration) -> Option<(bool, String)> {
    let mut child = Command::new(program)
        .args(args)
        .stdin(Stdio::null())
        .stderr(Stdio::null())
        .stdout(Stdio::piped())
        .spawn()
        .ok()?;
    let mut pipe = child.stdout.take()?;
    let (tx, rx) = mpsc::channel();
    thread::spawn(move || {
        let mut buf = Vec::new();
        let _ = pipe.read_to_end(&mut buf);
        let _ = tx.send(buf);
    });
    match rx.recv_timeout(timeout) {
        Ok(buf) => {
            let ok = child.wait().map(|s| s.success()).unwrap_or(false);
            Some((ok, String::from_utf8_lossy(&buf).into_owned()))
        }
        Err(_) => {
            let _ = child.kill();
            let _ = child.wait();
            None
        }
    }
}

fn command_output_t(program: &str, args: &[&str], ms: u64) -> Option<String> {
    let (ok, out) = run_timeout(program, args, Duration::from_millis(ms))?;
    ok.then(|| out.trim().to_string())
}

fn command_output(program: &str, args: &[&str]) -> Option<String> {
    command_output_t(program, args, 3000)
}

fn command_available(program: &str) -> bool {
    let Some(path) = env::var_os("PATH") else {
        return false;
    };
    env::split_paths(&path).any(|dir| {
        fs::metadata(dir.join(program))
            .map(|m| m.is_file() && m.permissions().mode() & 0o111 != 0)
            .unwrap_or(false)
    })
}

fn status_action(program: &str, args: &[&str]) -> Result<(), String> {
    let out = Command::new(program)
        .args(args)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::piped())
        .output()
        .map_err(|e| format!("{program}: {e}"))?;
    if out.status.success() {
        return Ok(());
    }
    let err = String::from_utf8_lossy(&out.stderr);
    Err(match err.lines().map(str::trim).find(|l| !l.is_empty()) {
        Some(line) => format!("{program}: {line}"),
        None => format!("{program} failed: {}", out.status),
    })
}

/// Start a long-lived program fully detached from this process.
fn spawn_detached(program: &str, args: &[String]) -> Result<(), String> {
    Command::new(program)
        .args(args)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .process_group(0)
        .spawn()
        .map(|_| ())
        .map_err(|e| format!("{program}: {e}"))
}

fn process_running(name: &str) -> bool {
    Command::new("pgrep")
        .args(["-x", name])
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|s| s.success())
        .unwrap_or(false)
}

fn read_trim(path: impl AsRef<Path>) -> Option<String> {
    fs::read_to_string(path).ok().map(|s| s.trim().to_string())
}

// ───────────────────────── telemetry: battery / audio / brightness ─────────────────────────

fn battery() -> Option<(u64, String)> {
    for entry in fs::read_dir("/sys/class/power_supply").ok()?.flatten() {
        if !entry.file_name().to_string_lossy().starts_with("BAT") {
            continue;
        }
        let base = entry.path();
        let Some(capacity) = read_trim(base.join("capacity")).and_then(|v| v.parse::<u64>().ok())
        else {
            continue;
        };
        let status = read_trim(base.join("status")).unwrap_or_else(|| "Unknown".into());
        return Some((capacity.min(100), status));
    }
    None
}

fn parse_volume(text: &str) -> Option<(u64, bool)> {
    let level = text.split_whitespace().nth(1)?.parse::<f32>().ok()?;
    Some((
        ((level * 100.0).round() as u64).min(150),
        text.contains("[MUTED]"),
    ))
}

fn volume() -> Option<(u64, bool)> {
    parse_volume(&command_output_t("wpctl", &["get-volume", "@DEFAULT_AUDIO_SINK@"], 1200)?)
}

fn backlight_dir() -> Option<PathBuf> {
    fs::read_dir("/sys/class/backlight")
        .ok()?
        .flatten()
        .map(|e| e.path())
        .next()
}

fn brightnessctl_info() -> Option<(u64, u64)> {
    let out = command_output("brightnessctl", &["-m", "info"])?;
    let f: Vec<&str> = out.lines().next()?.split(',').collect();
    if f.len() < 5 {
        return None;
    }
    Some((f[3].trim_end_matches('%').parse().ok()?, f[4].parse().ok()?))
}

fn brightness() -> Option<(u64, u64)> {
    static FALLBACK: OnceLock<bool> = OnceLock::new();
    if backlight_dir().is_none() {
        // no sysfs backlight: ask brightnessctl (leds, ddcci…), but only if it ever worked
        return if *FALLBACK.get_or_init(|| brightnessctl_info().is_some()) { brightnessctl_info() } else { None };
    }
    let base = backlight_dir()?;
    let current = read_trim(base.join("brightness"))?.parse::<u64>().ok()?;
    let max = read_trim(base.join("max_brightness"))?.parse::<u64>().ok()?;
    let pct = if max == 0 { 0 } else { (current * 100 / max).min(100) };
    Some((pct, max))
}

fn set_volume(value: &str) -> Result<(), String> {
    let percent = value
        .trim_end_matches('%')
        .parse::<f32>()
        .map_err(|_| "volume must be a number".to_string())?
        .clamp(0.0, 100.0);
    status_action(
        "wpctl",
        &["set-volume", "@DEFAULT_AUDIO_SINK@", &format!("{:.0}%", percent)],
    )
}

fn step_volume(value: &str) -> Result<(), String> {
    let step = value
        .parse::<i32>()
        .map_err(|_| "step must be an integer".to_string())?;
    let arg = if step >= 0 { format!("{step}%+") } else { format!("{}%-", -step) };
    status_action(
        "wpctl",
        &["set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", &arg],
    )
}

fn set_brightness(value: &str) -> Result<(), String> {
    let percent = value
        .trim_end_matches('%')
        .parse::<u64>()
        .map_err(|_| "brightness must be a number".to_string())?
        .min(100);
    // never let the screen go fully black by accident
    let percent = percent.max(1);
    if status_action("brightnessctl", &["set", &format!("{percent}%")]).is_ok() {
        return Ok(());
    }
    let base = backlight_dir().ok_or("no backlight device")?;
    let max = read_trim(base.join("max_brightness"))
        .and_then(|v| v.parse::<u64>().ok())
        .ok_or("invalid backlight maximum")?;
    fs::write(base.join("brightness"), (max * percent / 100).max(1).to_string())
        .map_err(|e| e.to_string())
}

fn step_brightness(value: &str) -> Result<(), String> {
    let step = value
        .parse::<i64>()
        .map_err(|_| "step must be an integer".to_string())?;
    let (now, _) = brightness().ok_or("no backlight device")?;
    set_brightness(&((now as i64 + step).clamp(1, 100)).to_string())
}

// ───────────────────────── system statistics ─────────────────────────

fn cpu_times() -> Option<(u64, u64)> {
    let text = fs::read_to_string("/proc/stat").ok()?;
    let v: Vec<u64> = text
        .lines()
        .next()?
        .split_whitespace()
        .skip(1)
        .filter_map(|x| x.parse().ok())
        .collect();
    if v.len() < 5 {
        return None;
    }
    Some((v.iter().take(8).sum(), v[3] + v[4]))
}

fn net_bytes() -> Option<(u64, u64)> {
    let text = fs::read_to_string("/proc/net/dev").ok()?;
    let (mut rx, mut tx) = (0u64, 0u64);
    for line in text.lines().skip(2) {
        let (name, rest) = line.split_once(':')?;
        let name = name.trim();
        if name == "lo" || name.starts_with("veth") || name.starts_with("docker") || name.starts_with("br-") {
            continue;
        }
        let f: Vec<u64> = rest.split_whitespace().filter_map(|x| x.parse().ok()).collect();
        if f.len() >= 9 {
            rx += f[0];
            tx += f[8];
        }
    }
    Some((rx, tx))
}

fn memory() -> Option<(u64, u64)> {
    let text = fs::read_to_string("/proc/meminfo").ok()?;
    let grab = |key: &str| -> Option<u64> {
        text.lines()
            .find(|l| l.starts_with(key))?
            .split_whitespace()
            .nth(1)?
            .parse::<u64>()
            .ok()
            .map(|kb| kb * 1024)
    };
    let total = grab("MemTotal:")?;
    Some((total.saturating_sub(grab("MemAvailable:")?), total))
}

fn cpu_temperature() -> Option<f64> {
    let preferred = ["k10temp", "coretemp", "zenpower", "cpu_thermal", "acpitz"];
    let mut best: Option<(usize, f64)> = None;
    for entry in fs::read_dir("/sys/class/hwmon").ok()?.flatten() {
        let base = entry.path();
        let Some(name) = read_trim(base.join("name")) else { continue };
        let Some(rank) = preferred.iter().position(|p| *p == name) else { continue };
        let Some(raw) = read_trim(base.join("temp1_input")).and_then(|v| v.parse::<f64>().ok()) else { continue };
        if best.map_or(true, |(r, _)| rank < r) {
            best = Some((rank, raw / 1000.0));
        }
    }
    best.map(|(_, t)| t).or_else(|| {
        read_trim("/sys/class/thermal/thermal_zone0/temp")
            .and_then(|v| v.parse::<f64>().ok())
            .map(|t| t / 1000.0)
    })
}

fn disk_usage() -> Option<(u64, u64)> {
    let out = command_output("df", &["-B1", "--output=size,used", "/"])?;
    let mut it = out.lines().nth(1)?.split_whitespace();
    let size: u64 = it.next()?.parse().ok()?;
    let used: u64 = it.next()?.parse().ok()?;
    Some((used, size))
}

struct Sampler {
    cpu: Option<(u64, u64)>,
    net: Option<(u64, u64, Instant)>,
}

impl Sampler {
    fn new() -> Self {
        Sampler { cpu: cpu_times(), net: net_bytes().map(|(r, t)| (r, t, Instant::now())) }
    }

    fn sample(&mut self, disk: Option<(u64, u64)>) -> Value {
        let cpu_now = cpu_times();
        let cpu = match (self.cpu, cpu_now) {
            (Some((t0, i0)), Some((t1, i1))) if t1 > t0 => {
                100.0 * (1.0 - (i1.saturating_sub(i0)) as f64 / (t1 - t0) as f64)
            }
            _ => 0.0,
        };
        self.cpu = cpu_now;

        let (mut down, mut up) = (0.0, 0.0);
        if let Some((r1, t1)) = net_bytes() {
            let now = Instant::now();
            if let Some((r0, t0, at)) = self.net {
                let dt = now.duration_since(at).as_secs_f64().max(0.001);
                down = r1.saturating_sub(r0) as f64 / dt;
                up = t1.saturating_sub(t0) as f64 / dt;
            }
            self.net = Some((r1, t1, now));
        }

        let (mem_used, mem_total) = memory().unwrap_or((0, 0));
        let (disk_used, disk_total) = disk.unwrap_or((0, 0));
        let load1 = read_trim("/proc/loadavg")
            .and_then(|s| s.split_whitespace().next().and_then(|v| v.parse::<f64>().ok()))
            .unwrap_or(0.0);
        let uptime = read_trim("/proc/uptime")
            .and_then(|s| s.split_whitespace().next().and_then(|v| v.parse::<f64>().ok()))
            .unwrap_or(0.0);
        let pct = |a: u64, b: u64| if b == 0 { 0.0 } else { 100.0 * a as f64 / b as f64 };
        json!({
            "cpu": cpu.clamp(0.0, 100.0).round(),
            "memPercent": pct(mem_used, mem_total).round(),
            "memUsed": mem_used, "memTotal": mem_total,
            "diskPercent": pct(disk_used, disk_total).round(),
            "diskUsed": disk_used, "diskTotal": disk_total,
            "temp": cpu_temperature().map(|t| t.round()),
            "netDown": down.round(), "netUp": up.round(),
            "load1": load1, "uptime": uptime.round(),
        })
    }
}

// ───────────────────────── niri ─────────────────────────

fn compositor() -> &'static str {
    if env::var_os("UMBRIEL_SOCKET").is_some() || command_available("umbriel") && env::var("XDG_SESSION_DESKTOP").unwrap_or_default().to_lowercase().contains("umbriel") {
        "umbriel"
    } else if env::var_os("NIRI_SOCKET").is_some() || command_available("niri") && env::var("XDG_SESSION_DESKTOP").unwrap_or_default().to_lowercase().contains("niri") {
        "niri"
    } else if command_available("niri") && !command_available("umbriel") {
        "niri"
    } else {
        "unknown"
    }
}

fn umbriel_json(kind: &str) -> Value {
    command_output_t("umbriel", &[kind, "--json"], 1200)
        .and_then(|t| serde_json::from_str::<Value>(&t).ok())
        .unwrap_or_else(|| json!([]))
}


fn niri_json(kind: &str) -> Value {
    let command = match kind {
        "windows" => "windows",
        "workspaces" => "workspaces",
        _ => return json!([]),
    };
    command_output_t("niri", &["msg", "-j", command], 1200)
        .and_then(|text| serde_json::from_str::<Value>(&text).ok())
        .map(|raw| {
            let Some(items) = raw.as_array() else { return json!([]); };
            Value::Array(items.iter().map(|v| {
                if kind == "windows" {
                    json!({
                        "id": v["id"], "title": v["title"], "app_id": v["app_id"],
                        "workspace_id": v["workspace_id"], "workspace": v["workspace_id"],
                        "output": v["output"], "focused": v["is_focused"],
                        "is_focused": v["is_focused"], "is_floating": v["is_floating"],
                        "is_fullscreen": v["is_fullscreen"], "is_urgent": v["is_urgent"]
                    })
                } else {
                    json!({
                        "id": v["id"], "name": v["name"], "idx": v["idx"], "index": v["idx"],
                        "output": v["output"], "is_active": v["is_active"], "active": v["is_active"],
                        "is_focused": v["is_focused"], "focused": v["is_focused"],
                        "layout": v["layout"], "window_count": v["window_count"]
                    })
                }
            }).collect())
        })
        .unwrap_or_else(|| json!([]))
}

fn compositor_json(kind: &str) -> Value {
    if compositor() == "umbriel" {
        let raw = umbriel_json(kind);
        if !raw.is_array() { return json!([]); }
        Value::Array(raw.as_array().unwrap().iter().map(|v| {
            if kind == "windows" {
                json!({"id": v["id"].as_str().unwrap_or("").to_string(), "title": v["title"], "app_id": v["app_id"], "workspace_id": v["workspace"], "workspace": v["workspace"], "output": v["output"], "focused": v["focused"], "is_focused": v["focused"], "is_floating": v["floating"], "is_fullscreen": v["fullscreen"], "is_urgent": v["urgent"]})
            } else {
                json!({"id": v["id"], "name": v["name"], "idx": v["index"], "index": v["index"], "output": v["output"], "is_active": v["active"], "active": v["active"], "is_focused": v["focused"], "focused": v["focused"], "layout": v["layout"], "window_count": v["window_count"]})
            }
        }).collect())
    } else { niri_json(kind) }
}

fn niri_action(args: &[String]) -> Result<(), String> {
    if args.is_empty() { return Err("missing compositor action".into()); }
    if compositor() == "umbriel" {
        let action = match args[0].as_str() {
            "toggle-overview" => "overview-toggle",
            "close-window" => "window-close",
            "focus-window" => "window-focus",
            "quit" => "session-quit",
            "screenshot" => "screenshot-region",
            "screenshot-screen" => "screenshot-output",
            "focus-workspace" => "workspace-switch",
            "move-window-to-workspace" => "window-move-to-workspace",
            "focus-column-left" => "window-focus-left",
            "focus-column-right" => "window-focus-right",
            "focus-window-up" => "window-focus-up",
            "focus-window-down" => "window-focus-down",
            "toggle-window-floating" => "window-toggle-floating",
            "toggle-window-fullscreen" => "window-toggle-fullscreen",
            "maximize-column" => "window-toggle-maximize",
            "show-hotkey-overlay" => "cheatsheet-toggle",
            "power-off-monitors" => "dpms-off",
            "power-on-monitors" => "dpms-on",
            "screenshot-window" => "screenshot-window",
            other => other,
        };
        let mut full = vec![action.to_string()];
        full.extend(args.iter().skip(1).cloned());
        let mut cli = vec!["msg"]; cli.extend(full.iter().map(String::as_str));
        return status_action("umbriel", &cli);
    }
    let mut full = vec!["msg", "action"];
    full.extend(args.iter().map(String::as_str));
    status_action("niri", &full)
}

fn focus_window(id: &str) -> Result<(), String> {
    if compositor() == "umbriel" { return status_action("umbriel", &["msg", "window-focus", id]); }
    id.parse::<u64>().map_err(|_| "window id must be a number".to_string())?;
    status_action("niri", &["msg", "action", "focus-window", "--id", id])
}

fn close_window(id: &str) -> Result<(), String> {
    if compositor() == "umbriel" { return status_action("umbriel", &["msg", "window-close", id]); }
    id.parse::<u64>().map_err(|_| "window id must be a number".to_string())?;
    status_action("niri", &["msg", "action", "close-window", "--id", id])
}

fn keyboard() -> Value {
    command_output_t("niri", &["msg", "-j", "keyboard-layouts"], 1200)
        .and_then(|t| serde_json::from_str::<Value>(&t).ok())
        .map(|v| json!({ "names": v["names"], "current": v["current_idx"] }))
        .unwrap_or_else(|| json!({ "names": [], "current": 0 }))
}

fn switch_layout(which: &str) -> Result<(), String> {
    match which {
        "next" | "prev" => niri_action(&["switch-layout".into(), which.into()]),
        n if n.parse::<u8>().is_ok() => niri_action(&["switch-layout".into(), n.into()]),
        _ => Err("expected next, prev or an index".into()),
    }
}

// ───────────────────────── network / bluetooth / power ─────────────────────────

/// Split an `nmcli -t` line on unescaped colons.
fn split_escaped(line: &str) -> Vec<String> {
    let mut fields = Vec::new();
    let mut cur = String::new();
    let mut chars = line.chars();
    while let Some(c) = chars.next() {
        match c {
            '\\' => {
                if let Some(n) = chars.next() {
                    cur.push(n);
                }
            }
            ':' => fields.push(std::mem::take(&mut cur)),
            c => cur.push(c),
        }
    }
    fields.push(cur);
    fields
}

fn known_wifi_profiles() -> Vec<String> {
    command_output("nmcli", &["-t", "-f", "NAME,TYPE", "connection", "show"])
        .unwrap_or_default()
        .lines()
        .filter_map(|l| {
            let f = split_escaped(l);
            (f.len() >= 2 && f[1].contains("wireless")).then(|| f[0].clone())
        })
        .collect()
}

fn wifi_state() -> Value {
    let radio = command_output("nmcli", &["-t", "-f", "WIFI", "radio"])
        .map(|s| s.to_ascii_lowercase())
        .unwrap_or_else(|| "unknown".into());
    let mut best: HashMap<String, (bool, u64, String)> = HashMap::new();
    if radio == "enabled" {
        let list = command_output(
            "nmcli",
            &["-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list", "--rescan", "no"],
        )
        .unwrap_or_default();
        for line in list.lines() {
            let f = split_escaped(line);
            if f.len() < 4 || f[1].is_empty() {
                continue;
            }
            let active = f[0].trim() == "*";
            let signal = f[2].parse::<u64>().unwrap_or(0);
            let entry = best.entry(f[1].clone()).or_insert((active, signal, f[3].clone()));
            if active || (!entry.0 && signal > entry.1) {
                *entry = (active || entry.0, signal.max(entry.1), f[3].clone());
            }
        }
    }
    let known = known_wifi_profiles();
    let mut networks: Vec<(String, bool, u64, String)> =
        best.into_iter().map(|(s, (a, g, sec))| (s, a, g, sec)).collect();
    networks.sort_by(|a, b| b.1.cmp(&a.1).then(b.2.cmp(&a.2)).then(a.0.cmp(&b.0)));
    networks.truncate(12);
    let connected = networks.iter().find(|n| n.1).map(|n| json!({"ssid": n.0, "signal": n.2}));
    json!({
        "radio": radio,
        "connected": connected,
        "networks": networks.iter().map(|(s, a, g, sec)| json!({
            "ssid": s, "active": a, "signal": g, "secure": !sec.is_empty() && sec != "--", "known": known.contains(s),
            "security": sec, "enterprise": sec.contains("802.1X")
        })).collect::<Vec<_>>(),
    })
}

fn wifi_connect(ssid: &str, password: Option<&str>, hidden: bool) -> Result<(), String> {
    if ssid.is_empty() {
        return Err("missing SSID".into());
    }
    let mut args = vec!["--wait", "25", "device", "wifi", "connect", ssid];
    if let Some(p) = password.filter(|p| !p.is_empty()) {
        args.extend(["password", p]);
    }
    if hidden {
        args.extend(["hidden", "yes"]);
    }
    status_action("nmcli", &args)
}

fn wifi_rescan() -> Result<(), String> {
    // nmcli refuses when a scan ran moments ago; that is not an error for us
    let _ = status_action("nmcli", &["device", "wifi", "rescan"]);
    Ok(())
}

fn wifi_disconnect(ssid: &str) -> Result<(), String> {
    status_action("nmcli", &["connection", "down", "id", ssid])
}

fn wifi_forget(ssid: &str) -> Result<(), String> {
    status_action("nmcli", &["connection", "delete", "id", ssid])
}

fn bluetooth_state() -> Value {
    let available = command_available("bluetoothctl");
    let show = if available { command_output("bluetoothctl", &["show"]).unwrap_or_default() } else { String::new() };
    let powered = show
        .lines()
        .find(|l| l.trim_start().starts_with("Powered:"))
        .map(|l| l.split_whitespace().last() == Some("yes"));
    let connected: Vec<String> = if powered == Some(true) {
        command_output("bluetoothctl", &["devices", "Connected"])
            .unwrap_or_default()
            .lines()
            .filter_map(|l| l.splitn(3, ' ').nth(2).map(str::to_string))
            .collect()
    } else {
        Vec::new()
    };
    json!({ "available": available, "powered": powered, "connected": connected })
}

fn toggle_wifi() -> Result<(), String> {
    let on = command_output("nmcli", &["-t", "-f", "WIFI", "radio"]).unwrap_or_default().eq_ignore_ascii_case("enabled");
    status_action("nmcli", &["radio", "wifi", if on { "off" } else { "on" }])
}

fn bluetooth_powered() -> Option<bool> {
    command_output("bluetoothctl", &["show"])?
        .lines()
        .find(|l| l.trim_start().starts_with("Powered:"))
        .map(|l| l.split_whitespace().last() == Some("yes"))
}

fn toggle_bluetooth() -> Result<(), String> {
    let on = bluetooth_powered().ok_or("bluetoothctl unavailable")?;
    status_action("bluetoothctl", &["power", if on { "off" } else { "on" }])
}

fn toggle_airplane() -> Result<(), String> {
    let wifi_on = command_output("nmcli", &["-t", "-f", "WIFI", "radio"]).unwrap_or_default().eq_ignore_ascii_case("enabled");
    let on = !wifi_on; // currently airplane → leave it
    let word = if on { "on" } else { "off" };
    let wifi = status_action("nmcli", &["radio", "all", word]);
    if command_available("bluetoothctl") {
        let _ = status_action("bluetoothctl", &["power", word]);
    }
    wifi
}

fn power_profile() -> Option<String> {
    command_output("powerprofilesctl", &["get"])
}

fn set_power_profile(name: &str) -> Result<(), String> {
    match name {
        "power-saver" | "balanced" | "performance" => status_action("powerprofilesctl", &["set", name]),
        _ => Err("unknown power profile".into()),
    }
}

fn night_light_active() -> bool {
    process_running("gammastep") || process_running("wlsunset")
}

fn set_night_light(on: bool, temp: u32) -> Result<(), String> {
    for name in ["gammastep", "wlsunset"] {
        let _ = status_action("pkill", &["-x", name]);
    }
    if !on {
        return Ok(());
    }
    let temp = temp.clamp(1500, 6500).to_string();
    if command_available("gammastep") {
        spawn_detached("gammastep", &["-O".into(), temp])
    } else if command_available("wlsunset") {
        let a = ["-t", temp.as_str(), "-T", temp.as_str(), "-S", "06:00", "-s", "18:00"];
        spawn_detached("wlsunset", &a.map(String::from))
    } else {
        Err("install gammastep or wlsunset".into())
    }
}

fn power(action: &str) -> Result<(), String> {
    match action {
        "poweroff" | "shutdown" => status_action("systemctl", &["poweroff"]),
        "reboot" => status_action("systemctl", &["reboot"]),
        "firmware" => status_action("systemctl", &["reboot", "--firmware-setup"]),
        "suspend" => status_action("systemctl", &["suspend"]),
        "logout" => niri_action(&["quit".into(), "--skip-confirmation".into()]),
        "lock" => status_action("loginctl", &["lock-session"]),
        _ => Err("unsupported power action".into()),
    }
}

// ───────────────────────── desktop entries (CLI fallback) ─────────────────────────

fn desktop_dirs() -> Vec<PathBuf> {
    let mut dirs = Vec::new();
    match env::var_os("XDG_DATA_HOME") {
        Some(d) => dirs.push(PathBuf::from(d).join("applications")),
        None => {
            if let Some(h) = env::var_os("HOME") {
                dirs.push(PathBuf::from(h).join(".local/share/applications"));
            }
        }
    }
    match env::var_os("XDG_DATA_DIRS") {
        Some(v) => dirs.extend(
            v.to_string_lossy().split(':').filter(|d| !d.is_empty()).map(|d| Path::new(d).join("applications")),
        ),
        None => dirs.extend([
            PathBuf::from("/usr/local/share/applications"),
            PathBuf::from("/usr/share/applications"),
        ]),
    }
    dirs
}

fn desktop_value(text: &str, key: &str) -> Option<String> {
    let mut in_entry = false;
    for line in text.lines() {
        let line = line.trim();
        if line.starts_with('[') {
            in_entry = line == "[Desktop Entry]";
            continue;
        }
        if in_entry {
            if let Some((k, v)) = line.split_once('=') {
                if k.trim() == key {
                    return Some(v.trim().to_string());
                }
            }
        }
    }
    None
}

fn discover_apps() -> Value {
    let mut found: HashMap<String, Value> = HashMap::new();
    for dir in desktop_dirs() {
        let Ok(entries) = fs::read_dir(dir) else { continue };
        for entry in entries.flatten() {
            let path = entry.path();
            if path.extension().and_then(|x| x.to_str()) != Some("desktop") {
                continue;
            }
            let id = entry.file_name().to_string_lossy().into_owned();
            if found.contains_key(&id) {
                continue;
            }
            let Ok(text) = fs::read_to_string(&path) else { continue };
            if desktop_value(&text, "Type").as_deref() != Some("Application")
                || desktop_value(&text, "NoDisplay").as_deref() == Some("true")
                || desktop_value(&text, "Hidden").as_deref() == Some("true")
            {
                continue;
            }
            let Some(exec) = desktop_value(&text, "Exec").filter(|e| !e.is_empty()) else { continue };
            let name = desktop_value(&text, "Name").unwrap_or_else(|| id.trim_end_matches(".desktop").into());
            found.insert(
                id.clone(),
                json!({"id": id, "name": name, "exec": exec, "icon": desktop_value(&text, "Icon")}),
            );
        }
    }
    let mut apps: Vec<Value> = found.into_values().collect();
    apps.sort_by_key(|a| a["name"].as_str().unwrap_or("").to_lowercase());
    Value::Array(apps)
}

fn tokenize_exec(exec: &str) -> Option<Vec<String>> {
    let (mut args, mut cur) = (Vec::new(), String::new());
    let (mut quote, mut escaped) = (None, false);
    for ch in exec.chars() {
        if escaped {
            cur.push(ch);
            escaped = false;
        } else if ch == '\\' && quote != Some('\'') {
            escaped = true;
        } else if let Some(q) = quote {
            if ch == q { quote = None } else { cur.push(ch) }
        } else if ch == '\'' || ch == '"' {
            quote = Some(ch);
        } else if ch.is_whitespace() {
            if !cur.is_empty() {
                args.push(std::mem::take(&mut cur));
            }
        } else {
            cur.push(ch);
        }
    }
    if escaped || quote.is_some() {
        return None;
    }
    if !cur.is_empty() {
        args.push(cur);
    }
    Some(args)
}

fn launch_desktop(id: &str, extra: &[String]) -> Result<(), String> {
    if id.contains('/') || id.contains("..") {
        return Err("invalid desktop id".into());
    }
    let path = desktop_dirs().into_iter().map(|d| d.join(id)).find(|p| p.is_file()).ok_or("desktop entry not found")?;
    let text = fs::read_to_string(path).map_err(|e| e.to_string())?;
    let mut args = tokenize_exec(&desktop_value(&text, "Exec").ok_or("desktop entry has no Exec")?)
        .ok_or("invalid quoted Exec field")?;
    args.retain(|a| !(a.starts_with('%') && a.len() == 2));
    args.extend(extra.iter().cloned());
    let program = args.first().cloned().ok_or("empty Exec field")?;
    spawn_detached(&program, &args[1..])
}

// ───────────────────────── network details ─────────────────────────

fn network_info() -> Value {
    let active = command_output("nmcli", &["-t", "-f", "NAME,TYPE,DEVICE", "connection", "show", "--active"]).unwrap_or_default();
    let mut list = Vec::new();
    for line in active.lines() {
        let f = split_escaped(line);
        if f.len() < 3 || f[1] == "loopback" || f[2].is_empty() {
            continue;
        }
        let details = command_output("nmcli", &["-t", "-f", "IP4.ADDRESS,IP4.GATEWAY,IP4.DNS,GENERAL.HWADDR", "device", "show", &f[2]]).unwrap_or_default();
        let pick = |prefix: &str| -> Option<String> {
            details.lines().find(|l| l.starts_with(prefix)).and_then(|l| l.split_once(':')).map(|(_, v)| v.replace("\\:", ":").trim().to_string()).filter(|v| !v.is_empty())
        };
        list.push(json!({
            "name": f[0], "type": f[1], "device": f[2],
            "ip": pick("IP4.ADDRESS"), "gateway": pick("IP4.GATEWAY"), "dns": pick("IP4.DNS"), "mac": pick("GENERAL.HWADDR"),
        }));
    }
    json!({ "connections": list, "editor": command_available("nm-connection-editor") })
}

// ───────────────────────── audio devices ─────────────────────────

fn pactl_devices(kind: &str, default: &str) -> Vec<Value> {
    let Some(text) = command_output("pactl", &["--format=json", "list", kind]) else { return Vec::new() };
    let Ok(Value::Array(items)) = serde_json::from_str::<Value>(&text) else { return Vec::new() };
    items
        .iter()
        .filter(|d| !d["name"].as_str().unwrap_or("").ends_with(".monitor"))
        .map(|d| {
            json!({
                "name": d["name"], "description": d["description"].as_str().unwrap_or(d["name"].as_str().unwrap_or("")),
                "muted": d["mute"], "default": d["name"].as_str() == Some(default),
            })
        })
        .collect()
}

fn audio_devices() -> Value {
    let sink = command_output("pactl", &["get-default-sink"]).unwrap_or_default();
    let source = command_output("pactl", &["get-default-source"]).unwrap_or_default();
    let mic = command_output("wpctl", &["get-volume", "@DEFAULT_AUDIO_SOURCE@"]).and_then(|t| parse_volume(&t));
    json!({
        "sinks": pactl_devices("sinks", &sink),
        "sources": pactl_devices("sources", &source),
        "micVolume": mic.map(|m| m.0), "micMuted": mic.map(|m| m.1),
        "pactl": command_available("pactl"),
    })
}

fn set_mic_volume(value: &str) -> Result<(), String> {
    let p = value.trim_end_matches('%').parse::<f32>().map_err(|_| "volume must be a number".to_string())?.clamp(0.0, 100.0);
    status_action("wpctl", &["set-volume", "@DEFAULT_AUDIO_SOURCE@", &format!("{:.0}%", p)])
}

// ───────────────────────── displays ─────────────────────────

fn outputs() -> Value {
    let Some(text) = command_output("niri", &["msg", "-j", "outputs"]) else { return json!([]) };
    let Ok(Value::Object(map)) = serde_json::from_str::<Value>(&text) else { return json!([]) };
    let mut list: Vec<Value> = map
        .iter()
        .map(|(name, o)| {
            let cur = o["current_mode"].as_u64().map(|i| i as usize);
            let modes = o["modes"].as_array().cloned().unwrap_or_default();
            let mode = cur.and_then(|i| modes.get(i)).cloned().unwrap_or(Value::Null);
            json!({
                "name": name, "make": o["make"], "model": o["model"],
                "enabled": !o["logical"].is_null(),
                "width": mode["width"], "height": mode["height"],
                "refresh": mode["refresh_rate"].as_f64().map(|r| (r / 100.0).round() / 10.0),
                "scale": o["logical"]["scale"], "transform": o["logical"]["transform"],
                "vrr": o["vrr_enabled"], "vrrSupported": o["vrr_supported"],
                "modes": modes.iter().map(|m| format!("{}x{}@{:.3}", m["width"], m["height"], m["refresh_rate"].as_f64().unwrap_or(0.0) / 1000.0)).collect::<Vec<_>>(),
            })
        })
        .collect();
    list.sort_by_key(|v| v["name"].as_str().unwrap_or("").to_string());
    Value::Array(list)
}

fn output_set(args: &[String]) -> Result<(), String> {
    let name = args.first().ok_or("missing output name")?;
    let what = args.get(1).map(String::as_str).ok_or("missing option")?;
    let value = args.get(2).map(String::as_str);
    let valid = match (what, value) {
        ("on" | "off", None) => true,
        ("scale", Some(v)) => v.parse::<f64>().map(|s| (0.25..=10.0).contains(&s)).unwrap_or(false),
        ("transform", Some(v)) => matches!(v, "normal" | "90" | "180" | "270" | "flipped" | "flipped-90" | "flipped-180" | "flipped-270"),
        ("vrr", Some(v)) => matches!(v, "on" | "off"),
        ("mode", Some(v)) => v.chars().all(|c| c.is_ascii_digit() || matches!(c, 'x' | '@' | '.')),
        _ => false,
    };
    if !valid {
        return Err("invalid display option".into());
    }
    let mut full = vec!["msg", "output", name.as_str(), what];
    if let Some(v) = value {
        full.push(v);
    }
    status_action("niri", &full)
}

// ───────────────────────── bluetooth devices ─────────────────────────

fn bluetooth_devices() -> Value {
    let list = command_output("bluetoothctl", &["devices"]).unwrap_or_default();
    let mut out = Vec::new();
    for line in list.lines().take(24) {
        let mut parts = line.splitn(3, ' ');
        let (_, Some(mac), Some(name)) = (parts.next(), parts.next(), parts.next()) else { continue };
        let info = command_output("bluetoothctl", &["info", mac]).unwrap_or_default();
        let flag = |key: &str| info.lines().any(|l| l.trim_start().starts_with(key) && l.trim_end().ends_with("yes"));
        let icon = info.lines().find_map(|l| l.trim_start().strip_prefix("Icon:")).map(|v| v.trim().to_string());
        let battery = info.lines().find_map(|l| l.trim_start().strip_prefix("Battery Percentage:")).and_then(|v| v.split('(').nth(1)).and_then(|v| v.trim_end_matches(')').trim().parse::<u64>().ok());
        out.push(json!({ "mac": mac, "name": name, "paired": flag("Paired:"), "connected": flag("Connected:"), "icon": icon, "battery": battery }));
    }
    Value::Array(out)
}

fn bluetooth_action(verb: &str, mac: &str) -> Result<(), String> {
    if mac.len() != 17 || !mac.chars().all(|c| c.is_ascii_hexdigit() || c == ':') {
        return Err("invalid device address".into());
    }
    status_action("bluetoothctl", &[verb, mac])
}

// ───────────────────────── profiles & theme export ─────────────────────────

fn config_home() -> PathBuf {
    env::var_os("XDG_CONFIG_HOME")
        .map(PathBuf::from)
        .or_else(|| env::var_os("HOME").map(|h| PathBuf::from(h).join(".config")))
        .unwrap_or_default()
        .join("mzm-shell")
}

fn clean_name(name: &str) -> Result<String, String> {
    let n = name.trim();
    if n.is_empty() || n.len() > 40 || !n.chars().all(|c| c.is_alphanumeric() || matches!(c, ' ' | '_' | '-' | '.')) || n.starts_with('.') {
        return Err("use letters, numbers, spaces, - _ . (max 40)".into());
    }
    Ok(n.to_string())
}

fn profile_list() -> Value {
    let mut names: Vec<String> = fs::read_dir(config_home().join("profiles"))
        .map(|d| d.flatten().filter_map(|e| e.file_name().to_string_lossy().strip_suffix(".json").map(str::to_string)).collect())
        .unwrap_or_default();
    names.sort_by_key(|n| n.to_lowercase());
    json!(names)
}

fn profile_save(name: &str) -> Result<(), String> {
    let name = clean_name(name)?;
    let dir = config_home().join("profiles");
    fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    fs::copy(config_home().join("settings.json"), dir.join(format!("{name}.json"))).map(|_| ()).map_err(|e| format!("cannot save: {e}"))
}

fn profile_load(name: &str) -> Result<(), String> {
    let name = clean_name(name)?;
    let src = config_home().join("profiles").join(format!("{name}.json"));
    let text = fs::read_to_string(&src).map_err(|_| "profile not found".to_string())?;
    serde_json::from_str::<Value>(&text).map_err(|_| "profile file is damaged".to_string())?;
    let dest = config_home().join("settings.json");
    let _ = fs::copy(&dest, config_home().join("settings.json.bak"));
    fs::write(&dest, text).map_err(|e| e.to_string())
}

fn profile_delete(name: &str) -> Result<(), String> {
    let name = clean_name(name)?;
    fs::remove_file(config_home().join("profiles").join(format!("{name}.json"))).map_err(|_| "profile not found".to_string())
}

fn parse_hex(hex: &str) -> Result<(u8, u8, u8), String> {
    let h = hex.trim_start_matches('#');
    if h.len() != 6 || !h.chars().all(|c| c.is_ascii_hexdigit()) {
        return Err("expected a colour like #60CDFF".into());
    }
    let v = u32::from_str_radix(h, 16).map_err(|e| e.to_string())?;
    Ok(((v >> 16) as u8, (v >> 8) as u8, v as u8))
}

/// Write the accent colour in formats other programs understand.
fn theme_export(hex: &str, dark: bool) -> Result<(), String> {
    let (r, g, b) = parse_hex(hex)?;
    let hex = format!("#{r:02x}{g:02x}{b:02x}");
    let dir = config_home().join("theme");
    fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    let on = if (r as u32 * 299 + g as u32 * 587 + b as u32 * 114) / 1000 > 140 { "#000000" } else { "#ffffff" };
    let write = |name: &str, text: String| fs::write(dir.join(name), text).map_err(|e| e.to_string());
    write("colors.json", json!({ "accent": hex, "onAccent": on, "dark": dark }).to_string())?;
    write("gtk.css", format!(
        "/* generated by mzm-shell — add to ~/.config/gtk-3.0/gtk.css and gtk-4.0/gtk.css:\n   @import url(\"file://{}/gtk.css\"); */\n@define-color accent_color {hex};\n@define-color accent_bg_color {hex};\n@define-color accent_fg_color {on};\n@define-color mzm_accent {hex};\n",
        dir.display()
    ))?;
    write("kitty.conf", format!("# include this file from kitty.conf\ncursor {hex}\nselection_background {hex}\nselection_foreground {on}\nactive_tab_background {hex}\nactive_tab_foreground {on}\nurl_color {hex}\n"))?;
    extras::theme_export_extra(&dir, &hex, on)?;
    write("foot.ini", format!("# include this file from foot.ini\n[colors]\nselection-background={}\nselection-foreground={}\nurls={}\n", &hex[1..], &on[1..], &hex[1..]))?;
    Ok(())
}

// ───────────────────────── system information ─────────────────────────

fn system_info() -> Value {
    let os = fs::read_to_string("/etc/os-release").unwrap_or_default();
    let pretty = os.lines().find_map(|l| l.strip_prefix("PRETTY_NAME=")).map(|v| v.trim_matches('"').to_string());
    let cpu = fs::read_to_string("/proc/cpuinfo").unwrap_or_default();
    let model = cpu.lines().find(|l| l.starts_with("model name")).and_then(|l| l.split_once(':')).map(|(_, v)| v.trim().to_string());
    let cores = cpu.lines().filter(|l| l.starts_with("processor")).count();
    let mem = memory().map(|m| m.1).unwrap_or(0);
    json!({
        "hostname": read_trim("/proc/sys/kernel/hostname"), "kernel": read_trim("/proc/sys/kernel/osrelease"),
        "distro": pretty, "cpu": model, "cores": cores, "memory": mem,
        "niri": command_output("niri", &["--version"]), "backend": VERSION,
        "session": env::var("XDG_CURRENT_DESKTOP").ok(),
    })
}

// ───────────────────────── wallpapers / icon themes / pickers ─────────────────────────

fn expand_home(p: &str) -> PathBuf {
    match (p.strip_prefix("~/"), env::var_os("HOME")) {
        (Some(rest), Some(h)) => PathBuf::from(h).join(rest),
        _ => PathBuf::from(p),
    }
}

fn xdg_pictures() -> Option<PathBuf> {
    let home = env::var_os("HOME")?;
    let text = fs::read_to_string(PathBuf::from(&home).join(".config/user-dirs.dirs")).ok()?;
    let line = text.lines().find(|l| l.starts_with("XDG_PICTURES_DIR"))?;
    let value = line.split_once('=')?.1.trim().trim_matches('"');
    Some(PathBuf::from(value.replace("$HOME", &home.to_string_lossy())))
}

fn is_image(p: &Path) -> bool {
    matches!(
        p.extension().and_then(|e| e.to_str()).map(str::to_ascii_lowercase).as_deref(),
        Some("jpg" | "jpeg" | "png" | "webp" | "bmp" | "gif" | "avif")
    )
}

fn walk_images(dir: &Path, depth: u8, out: &mut Vec<PathBuf>) {
    let Ok(entries) = fs::read_dir(dir) else { return };
    for e in entries.flatten() {
        let p = e.path();
        if p.is_dir() && depth > 0 {
            walk_images(&p, depth - 1, out);
        } else if p.is_file() && is_image(&p) {
            out.push(p);
        }
        if out.len() >= 600 {
            return;
        }
    }
}

fn list_images(dirs: &[String]) -> Value {
    let mut roots: Vec<PathBuf> = dirs.iter().filter(|d| !d.is_empty()).map(|d| expand_home(d)).collect();
    if roots.is_empty() {
        if let Some(p) = xdg_pictures() {
            roots.push(p.join("Wallpapers"));
            roots.push(p);
        }
        if let Some(h) = env::var_os("HOME") {
            roots.push(PathBuf::from(&h).join("Pictures/Wallpapers"));
            roots.push(PathBuf::from(&h).join("Pictures"));
        }
        roots.extend(["/usr/share/backgrounds", "/usr/share/wallpapers"].map(PathBuf::from));
    }
    let mut files = Vec::new();
    for r in &roots {
        walk_images(r, 2, &mut files);
    }
    files.sort();
    files.dedup();
    Value::Array(
        files
            .iter()
            .map(|p| {
                json!({
                    "path": p.to_string_lossy(),
                    "name": p.file_stem().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default(),
                    "dir": p.parent().map(|d| d.to_string_lossy().into_owned()).unwrap_or_default(),
                })
            })
            .collect(),
    )
}

fn system_icon_theme() -> Option<String> {
    if let Some(t) = command_output("gsettings", &["get", "org.gnome.desktop.interface", "icon-theme"]) {
        let t = t.trim_matches('\'').to_string();
        if !t.is_empty() {
            return Some(t);
        }
    }
    let home = env::var_os("HOME")?;
    for rel in [".config/gtk-3.0/settings.ini", ".config/gtk-4.0/settings.ini"] {
        if let Ok(text) = fs::read_to_string(PathBuf::from(&home).join(rel)) {
            if let Some(l) = text.lines().find(|l| l.trim_start().starts_with("gtk-icon-theme-name")) {
                return l.split_once('=').map(|(_, v)| v.trim().to_string());
            }
        }
    }
    None
}

fn icon_themes() -> Value {
    let mut dirs: Vec<PathBuf> = Vec::new();
    if let Some(h) = env::var_os("HOME") {
        dirs.push(PathBuf::from(&h).join(".local/share/icons"));
        dirs.push(PathBuf::from(&h).join(".icons"));
    }
    dirs.push("/usr/local/share/icons".into());
    dirs.push("/usr/share/icons".into());
    let mut themes: Vec<(String, String)> = Vec::new();
    for d in dirs {
        let Ok(entries) = fs::read_dir(d) else { continue };
        for e in entries.flatten() {
            let id = e.file_name().to_string_lossy().into_owned();
            let Ok(text) = fs::read_to_string(e.path().join("index.theme")) else { continue };
            // skip cursor-only themes and the hicolor fallback
            if id == "hicolor" || !text.lines().any(|l| l.starts_with("Directories=") && l.len() > 12) {
                continue;
            }
            let name = desktop_value(&text.replace("[Icon Theme]", "[Desktop Entry]"), "Name").unwrap_or_else(|| id.clone());
            if !themes.iter().any(|t| t.0 == id) {
                themes.push((id, name));
            }
        }
    }
    themes.sort_by_key(|t| t.1.to_lowercase());
    json!({
        "system": system_icon_theme(),
        "themes": themes.iter().map(|(id, name)| json!({"id": id, "name": name})).collect::<Vec<_>>(),
    })
}

fn pick_path(kind: &str) -> Result<String, String> {
    let dir = kind == "dir";
    let theme = kind == "theme";
    let candidates: Vec<(&str, Vec<&str>)> = vec![
        ("zenity", if theme { vec!["--file-selection", "--title=Choose a theme", "--file-filter=mzm-shell theme | *.mzmtheme"] }
                   else if dir { vec!["--file-selection", "--directory", "--title=Choose a folder"] }
                   else { vec!["--file-selection", "--title=Choose an image", "--file-filter=Images | *.jpg *.jpeg *.png *.webp *.bmp *.gif *.avif"] }),
        ("kdialog", if dir { vec!["--getexistingdirectory", "."] } else if theme { vec!["--getopenfilename", ".", "*.mzmtheme"] } else { vec!["--getopenfilename", ".", "image/*"] }),
        ("yad", if dir { vec!["--file", "--directory"] } else { vec!["--file"] }),
    ];
    for (prog, args) in candidates {
        if !command_available(prog) {
            continue;
        }
        let out = Command::new(prog).args(&args).stdin(Stdio::null()).stderr(Stdio::null()).output().map_err(|e| e.to_string())?;
        let path = String::from_utf8_lossy(&out.stdout).trim().to_string();
        return if out.status.success() && !path.is_empty() { Ok(path) } else { Err("cancelled".into()) };
    }
    Err("install zenity (or kdialog) to browse for files".into())
}

fn compositor_available() -> bool { compositor() == "niri" || compositor() == "umbriel" }

fn doctor() -> Vec<Value> {
    let check = |name: &str, ok: bool, detail: String, hint: &str| json!({"name": name, "ok": ok, "detail": detail, "hint": hint});
    let wp = volume();
    let br = brightness();
    let nm = command_output("nmcli", &["-t", "-f", "RUNNING", "general"]);
    let owner = command_output_t("busctl", &["--user", "status", "org.freedesktop.Notifications"], 1500)
        .and_then(|t| t.lines().find_map(|l| l.strip_prefix("Comm=").map(str::to_string)));
    let instances: usize = ["quickshell", "qs"].iter()
        .map(|n| command_output_t("pgrep", &["-x", n], 1000).map(|t| t.lines().count()).unwrap_or(0))
        .sum();
    vec![
        check(
            "Notification daemon",
            matches!(owner.as_deref(), None | Some("quickshell") | Some("qs")),
            owner.clone().unwrap_or_else(|| "free — mzm-shell will take it".into()),
            "Another daemon owns notifications (mako, dunst, swaync…). Stop it: systemctl --user disable --now <name>, then restart the shell",
        ),
        check(
            "Shell instances",
            instances <= 1,
            format!("{instances} quickshell process(es)"),
            "More than one Quickshell is running (an old or hung shell). Run: pkill -x quickshell; pkill -x qs; then start only mzm-shell",
        ),
        check("Compositor", compositor_available(), compositor().to_string(), "Run the shell inside a supported Niri or Umbriel session"),
        check("Audio (wpctl)", wp.is_some(), wp.map(|(v, m)| format!("{v}%{}", if m { " muted" } else { "" })).unwrap_or_else(|| "no default sink".into()), "Install wireplumber / pipewire-pulse and make sure wpctl works"),
        check("Brightness", br.is_some(), br.map(|(p, _)| format!("{p}%")).unwrap_or_else(|| "no controllable backlight".into()), "Laptop: install brightnessctl. External monitor: needs the ddcci driver"),
        check("Wi-Fi (NetworkManager)", nm.as_deref() == Some("running"), nm.unwrap_or_else(|| "nmcli missing".into()), "Install and enable NetworkManager"),
        check("Bluetooth", command_available("bluetoothctl"), "bluetoothctl".into(), "Install bluez-utils and enable bluetooth.service"),
        check("Power profiles", power_profile().is_some(), power_profile().unwrap_or_else(|| "unavailable".into()), "Install power-profiles-daemon"),
        check("Night light", command_available("gammastep") || command_available("wlsunset"), "gammastep / wlsunset".into(), "Install gammastep or wlsunset"),
        check("Clipboard (wl-copy)", command_available("wl-copy"), "wl-copy".into(), "Install wl-clipboard"),
        check("File picker", ["zenity", "kdialog", "yad"].iter().any(|p| command_available(p)), "zenity / kdialog / yad".into(), "Install zenity to browse for wallpapers"),
        check("Icon theme", system_icon_theme().is_some(), system_icon_theme().unwrap_or_else(|| "not detected".into()), "Set one with gsettings or gtk settings.ini"),
    ]
}

// ───────────────────────── snapshots ─────────────────────────

fn diagnostics() -> Value {
    let tools = ["niri", "wpctl", "brightnessctl", "nmcli", "bluetoothctl", "powerprofilesctl", "gammastep", "wlsunset", "systemctl", "loginctl", "grim", "playerctl"];
    let caps: Map<String, Value> = tools.iter().map(|t| (t.to_string(), json!(command_available(t)))).collect();
    json!({
        "version": VERSION,
        "capabilities": caps,
        "sysfsBattery": Path::new("/sys/class/power_supply").exists(),
        "sysfsBacklight": backlight_dir().is_some(),
        "wayland": env::var_os("WAYLAND_DISPLAY").is_some(),
        "niri": command_available("niri"),
    })
}

/// Probes that are too expensive (or too unreliable) to run every second.
/// In `watch` mode they run on a background thread, so a slow tool can never
/// delay the fast snapshots.
#[derive(Clone)]
struct Slow {
    wifi: Value,
    bluetooth: Value,
    disk: Option<(u64, u64)>,
    profile: Option<String>,
    night_light: bool,
    diagnostics: Value,
    mic: Option<(u64, bool)>,
}

impl Slow {
    fn new() -> Self {
        Slow { wifi: Value::Null, bluetooth: Value::Null, disk: None, profile: None, night_light: false, diagnostics: Value::Null, mic: None }
    }
    fn probe() -> Self {
        Slow {
            wifi: wifi_state(),
            bluetooth: bluetooth_state(),
            disk: disk_usage(),
            profile: power_profile(),
            night_light: night_light_active(),
            diagnostics: diagnostics(),
            mic: command_output_t("wpctl", &["get-volume", "@DEFAULT_AUDIO_SOURCE@"], 1500).and_then(|t| parse_volume(&t)),
        }
    }
}

fn snapshot(sampler: &mut Sampler, slow: &Slow) -> Value {
    let bat = battery();
    let (vol, muted) = volume().unzip();
    let br = brightness();
    let niri = compositor() == "niri";
    let umbriel = compositor() == "umbriel";
    let compositor_available = niri || umbriel;
    let wifi_off = slow.wifi["radio"] == "disabled";
    let bt_off = slow.bluetooth["powered"] == json!(false);
    json!({
        "version": VERSION,
        "battery": bat.as_ref().map(|b| b.0),
        "batteryStatus": bat.as_ref().map(|b| b.1.clone()),
        "charging": bat.as_ref().map_or(false, |b| b.1 == "Charging" || b.1 == "Full"),
        "volume": vol, "muted": muted.unwrap_or(false),
        "brightness": br.map(|b| b.0), "brightnessMax": br.map(|b| b.1),
        "niriAvailable": compositor_available,
        "umbrielAvailable": umbriel,
        "compositor": compositor(),
        "workspaces": if compositor_available { compositor_json("workspaces") } else { json!([]) },
        "windows": if compositor_available { compositor_json("windows") } else { json!([]) },
        "stats": sampler.sample(slow.disk),
        "keyboard": if niri { keyboard() } else { json!({"names": [], "current": 0}) },
        "wifi": slow.wifi, "bluetooth": slow.bluetooth,
        "airplane": wifi_off && (bt_off || slow.bluetooth["available"] == json!(false)),
        "powerProfile": slow.profile, "nightLight": slow.night_light,
        "mic": slow.mic.map(|m| json!({"volume": m.0, "muted": m.1})),
        "diagnostics": slow.diagnostics,
    })
}

fn result_line(result: Result<(), String>) -> String {
    match result {
        Ok(()) => json!({"ok": true}).to_string(),
        Err(e) => json!({"ok": false, "error": e}).to_string(),
    }
}

fn arg<'a>(args: &'a [String], what: &str) -> Result<&'a str, String> {
    args.first().map(String::as_str).ok_or_else(|| format!("missing {what}"))
}

fn main() {
    let argv: Vec<String> = env::args_os().skip(1).map(|v| v.to_string_lossy().into_owned()).collect();
    let command = argv.first().map(String::as_str).unwrap_or("snapshot");
    let rest: &[String] = if argv.is_empty() { &[] } else { &argv[1..] };

    let line = match command {
        "snapshot" => {
            let mut sampler = Sampler::new();
            thread::sleep(Duration::from_millis(150));
            snapshot(&mut sampler, &Slow::probe()).to_string()
        }
        "watch" => {
            let interval = rest.first().and_then(|v| v.parse::<u64>().ok()).unwrap_or(1000).clamp(250, 10_000);
            let mut sampler = Sampler::new();

            // slow probes on their own thread; `force` makes them run again right away
            let shared = Arc::new(Mutex::new(Slow::new()));
            let force = Arc::new(AtomicBool::new(true));
            {
                let (shared, force) = (shared.clone(), force.clone());
                thread::spawn(move || {
                    let mut last: Option<Instant> = None;
                    loop {
                        if force.swap(false, Ordering::SeqCst) || last.map_or(true, |t| t.elapsed() >= SLOW_EVERY) {
                            let fresh = Slow::probe();
                            if let Ok(mut g) = shared.lock() {
                                *g = fresh;
                            }
                            last = Some(Instant::now());
                        }
                        thread::sleep(Duration::from_millis(150));
                    }
                });
            }

            // wake-ups for the main loop: true = full refresh (UI asked), false = niri event
            let (tx, rx) = mpsc::channel::<bool>();
            {
                let tx = tx.clone();
                thread::spawn(move || {
                    let stdin = io::stdin();
                    let mut buf = String::new();
                    while stdin.read_line(&mut buf).map(|n| n > 0).unwrap_or(false) {
                        buf.clear();
                        if tx.send(true).is_err() {
                            break;
                        }
                    }
                });
            }
            // niri pushes an event whenever windows / workspaces / layouts change:
            // wake up immediately instead of waiting for the next tick (polling stays as fallback)
            if compositor() == "niri" {
                let tx = tx.clone();
                thread::spawn(move || loop {
                    if let Ok(mut child) = Command::new("niri").args(["msg", "--json", "event-stream"]).stdin(Stdio::null()).stderr(Stdio::null()).stdout(Stdio::piped()).spawn() {
                        if let Some(out) = child.stdout.take() {
                            for line in io::BufRead::lines(io::BufReader::new(out)).map_while(Result::ok) {
                                // window titles / layouts change constantly: only wake for events the UI shows
                                const WANTED: [&str; 8] = ["WorkspacesChanged", "WorkspaceActivated", "WorkspaceActiveWindowChanged", "WindowsChanged",
                                    "WindowOpenedOrChanged", "WindowClosed", "WindowFocusChanged", "KeyboardLayout"];
                                if WANTED.iter().any(|w| line.contains(w)) && tx.send(false).is_err() {
                                    return;
                                }
                            }
                        }
                        let _ = child.wait();
                    }
                    thread::sleep(Duration::from_secs(3));
                });
            }
            drop(tx);

            let stdout = io::stdout();
            let mut out = stdout.lock();
            let mut last_emit: Option<Instant> = None;
            loop {
                // rate limit: event-driven snapshots at most every 250 ms
                if let Some(t) = last_emit {
                    let since = t.elapsed();
                    if since < Duration::from_millis(250) {
                        thread::sleep(Duration::from_millis(250) - since);
                    }
                }
                let started = Instant::now();
                last_emit = Some(started);
                let slow = shared.lock().map(|g| g.clone()).unwrap_or_else(|_| Slow::new());
                // a closed pipe means the shell went away: exit instead of leaking
                if writeln!(out, "{}", snapshot(&mut sampler, &slow)).is_err() || out.flush().is_err() {
                    break;
                }
                let wait = Duration::from_millis(interval).saturating_sub(started.elapsed());
                match rx.recv_timeout(wait) {
                    Ok(full) => {
                        // coalesce bursts of events into one snapshot
                        let mut full = full;
                        thread::sleep(Duration::from_millis(25));
                        while let Ok(f) = rx.try_recv() {
                            full |= f;
                        }
                        if full {
                            force.store(true, Ordering::SeqCst);
                        }
                    }
                    Err(mpsc::RecvTimeoutError::Timeout) => {}
                    Err(mpsc::RecvTimeoutError::Disconnected) => thread::sleep(wait),
                }
            }
            return;
        }
        "version" | "--version" | "-V" => VERSION.to_string(),
        "diagnostics" => diagnostics().to_string(),
        "apps" => discover_apps().to_string(),
        "wifi-scan" => wifi_state().to_string(),
        "bluetooth" => bluetooth_state().to_string(),
        "wifi-toggle" => result_line(toggle_wifi()),
        "wifi-connect" => result_line(arg(rest, "SSID").and_then(|s| wifi_connect(s, rest.get(1).map(String::as_str), rest.get(2).map(String::as_str) == Some("hidden")))),
        "wifi-rescan" => result_line(wifi_rescan()),
        "wifi-disconnect" => result_line(arg(rest, "SSID").and_then(wifi_disconnect)),
        "wifi-forget" => result_line(arg(rest, "SSID").and_then(wifi_forget)),
        "switch-layout" => result_line(arg(rest, "next|prev|index").and_then(switch_layout)),
        "wallpapers" => list_images(rest).to_string(),
        "network-info" => network_info().to_string(),
        "audio-devices" => audio_devices().to_string(),
        "set-default-sink" => result_line(arg(rest, "sink").and_then(|n| status_action("pactl", &["set-default-sink", n]))),
        "set-default-source" => result_line(arg(rest, "source").and_then(|n| status_action("pactl", &["set-default-source", n]))),
        "mic-mute" => result_line(status_action("wpctl", &["set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"])),
        "set-mic-volume" => result_line(arg(rest, "volume").and_then(set_mic_volume)),
        "outputs" => outputs().to_string(),
        "output" => result_line(output_set(rest)),
        "bluetooth-devices" => bluetooth_devices().to_string(),
        "bluetooth-connect" => result_line(arg(rest, "address").and_then(|m| bluetooth_action("connect", m))),
        "bluetooth-disconnect" => result_line(arg(rest, "address").and_then(|m| bluetooth_action("disconnect", m))),
        "system-info" => system_info().to_string(),
        "top-processes" => extras::top_processes().to_string(),
        "kill-process" => result_line(arg(rest, "pid").and_then(|p| extras::kill_process(p, rest.get(1).map(String::as_str) == Some("force")))),
        "app-volumes" => extras::app_volumes().to_string(),
        "set-app-volume" => result_line(match (rest.first(), rest.get(1)) { (Some(i), Some(v)) => extras::set_app_volume(i, v), _ => Err("usage: set-app-volume ID PERCENT".into()) }),
        "mute-app" => result_line(arg(rest, "id").and_then(extras::mute_app)),
        "vpn-list" => extras::vpn_list().to_string(),
        "vpn-toggle" => result_line(arg(rest, "name").and_then(extras::vpn_toggle)),
        "hotspot-status" => extras::hotspot_status().to_string(),
        "hotspot" => result_line(match rest.first().map(String::as_str) {
            Some("on") => extras::hotspot(true, rest.get(1).map(String::as_str), rest.get(2).map(String::as_str)),
            Some("off") => extras::hotspot(false, None, None),
            _ => Err("usage: hotspot on SSID PASSWORD | off".into()),
        }),
        "projects" => extras::projects(rest).to_string(),
        "ssh-hosts" => extras::ssh_hosts().to_string(),
        "services" => match extras::services(rest.first().map(String::as_str).unwrap_or("user")) { Ok(v) => v.to_string(), Err(e) => json!({"ok": false, "error": e}).to_string() },
        "service-action" => result_line(match (rest.first(), rest.get(1), rest.get(2)) { (Some(a), Some(b), Some(c)) => extras::service_action(a, b, c), _ => Err("usage: service-action user|system NAME start|stop|restart".into()) }),
        "containers" => extras::containers().to_string(),
        "container-action" => result_line(match (rest.first(), rest.get(1)) { (Some(a), Some(b)) => extras::container_action(a, b), _ => Err("usage: container-action ID start|stop|restart".into()) }),
        "listening-ports" => extras::listening_ports().to_string(),
        "weather" => match extras::weather(rest.first().map(String::as_str).unwrap_or("")) { Ok(v) => v.to_string(), Err(e) => json!({"ok": false, "error": e}).to_string() },
        "kdeconnect-devices" => extras::kdeconnect_devices().to_string(),
        "kdeconnect-ping" => result_line(arg(rest, "device").and_then(extras::kdeconnect_ping)),
        "kdeconnect-share" => result_line(match (rest.first(), rest.get(1)) { (Some(a), Some(b)) => extras::kdeconnect_share(a, b), _ => Err("usage: kdeconnect-share DEVICE FILE".into()) }),
        "pick-color" => match extras::pick_color() { Ok(c) => json!({"ok": true, "hex": c}).to_string(), Err(e) => json!({"ok": false, "error": e}).to_string() },
        "record-status" => extras::recording_status().to_string(),
        "record-start" => match extras::record_start(rest.first().map(String::as_str).unwrap_or("screen"), rest.get(1).map(String::as_str) == Some("audio")) { Ok(d) => json!({"ok": true, "dir": d}).to_string(), Err(e) => json!({"ok": false, "error": e}).to_string() },
        "record-stop" => result_line(extras::record_stop()),
        "scan-qr" => match extras::scan_qr() { Ok(t) => json!({"ok": true, "text": t}).to_string(), Err(e) => json!({"ok": false, "error": e}).to_string() },
        "pack-read" => match arg(rest, "file").and_then(extras::pack_read) { Ok(v) => v.to_string(), Err(e) => json!({"ok": false, "error": e}).to_string() },
        "packs" => extras::packs(rest.first().map(String::as_str).unwrap_or("")).to_string(),
        "pack-export" => result_line(arg(rest, "path").and_then(extras::pack_export)),
        "plugins" => extras::plugins().to_string(),
        "clip-prune" => result_line(arg(rest, "keep").and_then(extras::clip_prune)),
        "profile-list" => profile_list().to_string(),
        "profile-save" => result_line(arg(rest, "name").and_then(profile_save)),
        "profile-load" => result_line(arg(rest, "name").and_then(profile_load)),
        "profile-delete" => result_line(arg(rest, "name").and_then(profile_delete)),
        "theme-export" => result_line(arg(rest, "colour").and_then(|c| theme_export(c, rest.get(1).map(String::as_str) != Some("light")))),
        "niri-config" => match rest.first().map(String::as_str) {
            Some("get") | None => niri_config::get_all().to_string(),
            Some("set") => result_line(match (rest.get(1), rest.get(2)) {
                (Some(k), Some(v)) => niri_config::set(k, v),
                _ => Err("usage: niri-config set KEY VALUE".into()),
            }),
            Some("xray") => result_line(match rest.get(1).map(String::as_str) {
                Some("off") => niri_config::set_nonxray(true),   // non-xray = real see-through glass
                Some("on") => niri_config::set_nonxray(false),
                _ => Err("usage: niri-config xray on|off".into()),
            }),
            Some("validate") => result_line(niri_config::validate()),
            Some("restore") => result_line(niri_config::restore_latest()),
            Some("path") => json!({"ok": true, "path": niri_config::config_path().to_string_lossy()}).to_string(),
            Some(_) => result_line(Err("niri-config: get | set KEY VALUE | validate | restore | path".into())),
        },
        "icon-themes" => icon_themes().to_string(),
        "pick" => match pick_path(rest.first().map(String::as_str).unwrap_or("image")) {
            Ok(p) => json!({"ok": true, "path": p}).to_string(),
            Err(e) => json!({"ok": false, "error": e}).to_string(),
        },
        "doctor" => {
            let report = doctor();
            if rest.first().map(String::as_str) == Some("--text") {
                for c in &report {
                    let mark = if c["ok"] == true { "ok  " } else { "FAIL" };
                    println!("[{mark}] {:<26} {}", c["name"].as_str().unwrap_or(""), c["detail"].as_str().unwrap_or(""));
                    if c["ok"] != true {
                        println!("       → {}", c["hint"].as_str().unwrap_or(""));
                    }
                }
                return;
            }
            Value::Array(report).to_string()
        }
        "bluetooth-toggle" => result_line(toggle_bluetooth()),
        "airplane-toggle" => result_line(toggle_airplane()),
        "night-light" => result_line({
            let temp = rest.get(1).and_then(|t| t.parse::<u32>().ok()).unwrap_or(3800);
            match arg(rest, "on|off|toggle") {
                Ok("on") => set_night_light(true, temp),
                Ok("off") => set_night_light(false, temp),
                Ok("toggle") => set_night_light(!night_light_active(), temp),
                Ok(_) => Err("expected on, off or toggle".into()),
                Err(e) => Err(e),
            }
        }),
        "power-profile" => result_line(arg(rest, "profile").and_then(set_power_profile)),
        "launch" => result_line(arg(rest, "desktop id").and_then(|id| launch_desktop(id, &rest[1..]))),
        "niri-action" => result_line(niri_action(rest)),
        "focus-window" => result_line(arg(rest, "window id").and_then(focus_window)),
        "close-window" => result_line(arg(rest, "window id").and_then(close_window)),
        "set-volume" => result_line(arg(rest, "volume").and_then(set_volume)),
        "volume-step" => result_line(arg(rest, "step").and_then(step_volume)),
        "set-brightness" => result_line(arg(rest, "brightness").and_then(set_brightness)),
        "brightness-step" => result_line(arg(rest, "step").and_then(step_brightness)),
        "toggle-mute" => result_line(status_action("wpctl", &["set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])),
        "power" => result_line(arg(rest, "power action").and_then(power)),
        _ => {
            eprintln!(
                "mzm-shell-backend {VERSION}\nusage: mzm-shell-backend <command>\n  snapshot | watch [ms] | version | diagnostics | apps | wifi-scan | bluetooth\n  wifi-toggle | wifi-connect SSID [PASSWORD] [hidden] | wifi-rescan | wifi-forget SSID | switch-layout next|prev|N\n  wallpapers [DIR...] | icon-themes | pick image|dir | doctor [--text]\n  wifi-toggle | bluetooth-toggle | airplane-toggle\n  night-light on|off|toggle [TEMP] | power-profile power-saver|balanced|performance\n  launch ID [ARGS...] | niri-action ACTION... | focus-window ID | close-window ID\n  set-volume N | volume-step ±N | set-brightness N | brightness-step ±N | toggle-mute\n  power poweroff|reboot|suspend|logout|lock"
            );
            std::process::exit(2);
        }
    };
    println!("{line}");
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn nmcli_fields_respect_escapes() {
        assert_eq!(split_escaped(r"*:My\:Net:77:WPA2"), vec!["*", "My:Net", "77", "WPA2"]);
        assert_eq!(split_escaped(":Open:10:"), vec!["", "Open", "10", ""]);
    }

    #[test]
    fn volume_parsing() {
        assert_eq!(parse_volume("Volume: 0.45"), Some((45, false)));
        assert_eq!(parse_volume("Volume: 0.30 [MUTED]"), Some((30, true)));
        assert_eq!(parse_volume("garbage"), None);
    }

    #[test]
    fn exec_tokenizing() {
        assert_eq!(tokenize_exec(r#"foo --a "b c" 'd e' %U"#).unwrap(), vec!["foo", "--a", "b c", "d e", "%U"]);
        assert!(tokenize_exec(r#"foo "unterminated"#).is_none());
    }

    #[test]
    fn desktop_entry_section_only() {
        let t = "[Desktop Entry]\nName=App\n[Desktop Action x]\nName=Other\n";
        assert_eq!(desktop_value(t, "Name").as_deref(), Some("App"));
    }

    #[test]
    fn image_filter() {
        assert!(is_image(Path::new("/a/b.JPG")) && is_image(Path::new("x.webp")));
        assert!(!is_image(Path::new("notes.txt")) && !is_image(Path::new("noext")));
    }

    #[test]
    fn layout_argument_validation() {
        assert!(switch_layout("bogus").is_err());
    }

    #[test]
    fn snapshot_is_valid_json() {
        let mut s = Sampler::new();
        let v = snapshot(&mut s, &Slow::new());
        assert!(v["stats"].is_object() && v["workspaces"].is_array());
    }
}
