//! Extra tools used by the 2.x panels: processes, per-app audio, VPN / hotspot,
//! developer helpers, weather, phone, capture, theme packs and plugins.

use super::{command_available, command_output, command_output_t, expand_home, run_timeout, spawn_detached, split_escaped, status_action};
use serde_json::{json, Value};
use std::env;
use std::fs;
use std::path::{Path, PathBuf};
use std::time::Duration;

fn home() -> PathBuf {
    env::var_os("HOME").map(PathBuf::from).unwrap_or_default()
}

fn cfg_dir() -> PathBuf {
    env::var_os("XDG_CONFIG_HOME").map(PathBuf::from).unwrap_or_else(|| home().join(".config")).join("mzm-shell")
}

fn safe_unit(name: &str) -> bool {
    !name.is_empty() && name.len() < 120 && name.chars().all(|c| c.is_ascii_alphanumeric() || matches!(c, '@' | '.' | '_' | ':' | '-' | '\\'))
}

// ───────────────────────── processes ─────────────────────────

pub fn top_processes() -> Value {
    let Some(text) = command_output_t("ps", &["-eo", "pid=,pcpu=,pmem=,user=,comm=", "--sort=-pcpu"], 2500) else { return json!([]) };
    let mut out = Vec::new();
    for line in text.lines() {
        let f: Vec<&str> = line.split_whitespace().collect();
        if f.len() < 5 {
            continue;
        }
        let name = f[4..].join(" ");
        if name == "ps" {
            continue;
        }
        out.push(json!({ "pid": f[0].parse::<u64>().unwrap_or(0), "cpu": f[1].parse::<f64>().unwrap_or(0.0), "mem": f[2].parse::<f64>().unwrap_or(0.0), "user": f[3], "name": name }));
        if out.len() >= 14 {
            break;
        }
    }
    Value::Array(out)
}

pub fn kill_process(pid: &str, force: bool) -> Result<(), String> {
    let n: u64 = pid.parse().map_err(|_| "invalid pid".to_string())?;
    if n <= 1 {
        return Err("refusing to signal this process".into());
    }
    status_action("kill", &[if force { "-KILL" } else { "-TERM" }, pid])
}

// ───────────────────────── per-app audio ─────────────────────────

pub fn app_volumes() -> Value {
    let Some(text) = command_output_t("pactl", &["--format=json", "list", "sink-inputs"], 2500) else { return json!([]) };
    let Ok(Value::Array(items)) = serde_json::from_str::<Value>(&text) else { return json!([]) };
    Value::Array(
        items
            .iter()
            .map(|d| {
                let vol = d["volume"].as_object().and_then(|m| m.values().next()).and_then(|c| c["value_percent"].as_str()).and_then(|s| s.trim_end_matches('%').parse::<u64>().ok()).unwrap_or(0);
                let props = &d["properties"];
                json!({
                    "id": d["index"], "muted": d["mute"], "volume": vol,
                    "name": props["application.name"].as_str().or(props["media.name"].as_str()).unwrap_or("Application"),
                    "icon": props["application.icon_name"].as_str().unwrap_or(""),
                    "title": props["media.name"].as_str().unwrap_or(""),
                })
            })
            .collect(),
    )
}

pub fn set_app_volume(id: &str, pct: &str) -> Result<(), String> {
    id.parse::<u64>().map_err(|_| "invalid stream id".to_string())?;
    let p = pct.trim_end_matches('%').parse::<u64>().map_err(|_| "invalid volume".to_string())?.min(150);
    status_action("pactl", &["set-sink-input-volume", id, &format!("{p}%")])
}

pub fn mute_app(id: &str) -> Result<(), String> {
    id.parse::<u64>().map_err(|_| "invalid stream id".to_string())?;
    status_action("pactl", &["set-sink-input-mute", id, "toggle"])
}

// ───────────────────────── VPN & hotspot ─────────────────────────

pub fn vpn_list() -> Value {
    let text = command_output_t("nmcli", &["-t", "-f", "NAME,TYPE,DEVICE", "connection", "show"], 3000).unwrap_or_default();
    Value::Array(
        text.lines()
            .filter_map(|l| {
                let f = split_escaped(l);
                (f.len() >= 3 && matches!(f[1].as_str(), "vpn" | "wireguard")).then(|| json!({ "name": f[0], "type": f[1], "active": !f[2].is_empty() }))
            })
            .collect(),
    )
}

pub fn vpn_toggle(name: &str) -> Result<(), String> {
    let active = vpn_list().as_array().map_or(false, |l| l.iter().any(|v| v["name"] == name && v["active"] == true));
    status_action("nmcli", &["connection", if active { "down" } else { "up" }, "id", name])
}

pub fn hotspot_status() -> Value {
    let text = command_output_t("nmcli", &["-t", "-f", "NAME,TYPE,DEVICE", "connection", "show", "--active"], 3000).unwrap_or_default();
    let active = text.lines().any(|l| {
        let f = split_escaped(l);
        f.len() >= 2 && f[0] == "Hotspot" && f[1].contains("wireless")
    });
    json!({ "active": active })
}

pub fn hotspot(on: bool, ssid: Option<&str>, pass: Option<&str>) -> Result<(), String> {
    if !on {
        return status_action("nmcli", &["connection", "down", "Hotspot"]);
    }
    let (s, p) = (ssid.unwrap_or("mzm-hotspot"), pass.unwrap_or(""));
    if p.len() < 8 {
        return Err("hotspot password needs at least 8 characters".into());
    }
    status_action("nmcli", &["device", "wifi", "hotspot", "ssid", s, "password", p])
}

// ───────────────────────── developer tools ─────────────────────────

fn find_repos(dir: &Path, depth: u8, out: &mut Vec<PathBuf>) {
    let Ok(entries) = fs::read_dir(dir) else { return };
    for e in entries.flatten() {
        let p = e.path();
        if !p.is_dir() || e.file_name().to_string_lossy().starts_with('.') || e.file_name() == "node_modules" || e.file_name() == "target" {
            continue;
        }
        if p.join(".git").exists() {
            out.push(p);
        } else if depth > 0 {
            find_repos(&p, depth - 1, out);
        }
        if out.len() >= 200 {
            return;
        }
    }
}

pub fn projects(dirs: &[String]) -> Value {
    let roots: Vec<PathBuf> = if dirs.is_empty() {
        ["Projects", "projects", "dev", "Dev", "code", "Code", "src", "Documents/GitHub", "github", "GitHub", "work"].iter().map(|d| home().join(d)).collect()
    } else {
        dirs.iter().map(|d| expand_home(d)).collect()
    };
    let mut repos = Vec::new();
    for r in &roots {
        find_repos(r, 2, &mut repos);
    }
    repos.sort();
    repos.dedup();
    Value::Array(
        repos
            .iter()
            .map(|p| {
                let branch = fs::read_to_string(p.join(".git/HEAD")).ok().and_then(|h| h.trim().strip_prefix("ref: refs/heads/").map(str::to_string));
                json!({ "name": p.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default(), "path": p.to_string_lossy(), "branch": branch })
            })
            .collect(),
    )
}

pub fn ssh_hosts() -> Value {
    let text = fs::read_to_string(home().join(".ssh/config")).unwrap_or_default();
    let mut hosts: Vec<String> = text
        .lines()
        .filter_map(|l| l.trim().strip_prefix("Host ").or_else(|| l.trim().strip_prefix("host ")))
        .flat_map(|rest| rest.split_whitespace().map(str::to_string).collect::<Vec<_>>())
        .filter(|h| !h.contains('*') && !h.contains('?') && !h.starts_with('!'))
        .collect();
    hosts.sort();
    hosts.dedup();
    json!(hosts)
}

pub fn services(scope: &str) -> Result<Value, String> {
    let args: &[&str] = match scope {
        "user" => &["--user", "list-units", "--type=service", "--all", "--no-legend", "--plain", "--no-pager"],
        "system" => &["list-units", "--type=service", "--all", "--no-legend", "--plain", "--no-pager"],
        _ => return Err("scope must be user or system".into()),
    };
    let text = command_output_t("systemctl", args, 4000).ok_or("systemctl is not available")?;
    let mut list: Vec<Value> = text
        .lines()
        .filter_map(|l| {
            let f: Vec<&str> = l.split_whitespace().collect();
            (f.len() >= 4 && f[0].ends_with(".service") && f[1] == "loaded").then(|| json!({ "name": f[0], "active": f[2], "sub": f[3], "description": f[4..].join(" ") }))
        })
        .collect();
    list.sort_by_key(|v| (v["active"] != "active", v["active"] != "failed", v["name"].as_str().unwrap_or("").to_string()));
    list.truncate(150);
    Ok(Value::Array(list))
}

pub fn service_action(scope: &str, name: &str, action: &str) -> Result<(), String> {
    if !safe_unit(name) || !matches!(action, "start" | "stop" | "restart") {
        return Err("invalid service request".into());
    }
    match scope {
        "user" => status_action("systemctl", &["--user", action, name]),
        "system" => status_action("pkexec", &["systemctl", action, name]),
        _ => Err("scope must be user or system".into()),
    }
}

fn container_tool() -> Option<&'static str> {
    ["docker", "podman"].into_iter().find(|t| command_available(t))
}

pub fn containers() -> Value {
    let Some(tool) = container_tool() else { return json!({ "tool": null, "items": [] }) };
    let text = command_output_t(tool, &["ps", "-a", "--format", "{{json .}}"], 4000).unwrap_or_default();
    let items: Vec<Value> = text
        .lines()
        .filter_map(|l| serde_json::from_str::<Value>(l).ok())
        .map(|d| json!({
            "id": d["ID"].as_str().or(d["Id"].as_str()).unwrap_or(""), "name": d["Names"].as_str().map(str::to_string).or_else(|| d["Names"][0].as_str().map(str::to_string)).unwrap_or_default(),
            "image": d["Image"], "state": d["State"], "status": d["Status"],
        }))
        .collect();
    json!({ "tool": tool, "items": items })
}

pub fn container_action(id: &str, action: &str) -> Result<(), String> {
    if id.is_empty() || !id.chars().all(|c| c.is_ascii_alphanumeric()) || !matches!(action, "start" | "stop" | "restart") {
        return Err("invalid container request".into());
    }
    let tool = container_tool().ok_or("docker / podman not found")?;
    status_action(tool, &[action, id])
}

pub fn listening_ports() -> Value {
    let text = command_output_t("ss", &["-H", "-ltnp"], 3000).unwrap_or_default();
    Value::Array(
        text.lines()
            .filter_map(|l| {
                let f: Vec<&str> = l.split_whitespace().collect();
                if f.len() < 5 {
                    return None;
                }
                let local = f[3];
                let port = local.rsplit(':').next()?.to_string();
                let proc = f.get(5).and_then(|p| p.split('"').nth(1)).unwrap_or("").to_string();
                Some(json!({ "address": local, "port": port, "process": proc }))
            })
            .take(40)
            .collect(),
    )
}

// ───────────────────────── weather (opt-in, wttr.in) ─────────────────────────

pub fn weather(city: &str) -> Result<Value, String> {
    if !command_available("curl") {
        return Err("curl is not installed".into());
    }
    let city: String = city.chars().filter(|c| c.is_alphanumeric() || matches!(c, ' ' | ',' | '-' | '_')).collect::<String>().trim().replace(' ', "+");
    let url = format!("https://wttr.in/{city}?format=j1");
    let (ok, text) = run_timeout("curl", &["-fsS", "-m", "8", &url], Duration::from_secs(10)).ok_or("weather request timed out")?;
    if !ok {
        return Err("weather service unreachable".into());
    }
    let d: Value = serde_json::from_str(&text).map_err(|_| "unexpected weather reply".to_string())?;
    let cur = &d["current_condition"][0];
    let days: Vec<Value> = d["weather"].as_array().map(|w| w.iter().take(3).map(|x| json!({
        "date": x["date"], "max": x["maxtempC"], "min": x["mintempC"],
        "desc": x["hourly"][4]["weatherDesc"][0]["value"],
    })).collect()).unwrap_or_default();
    Ok(json!({
        "place": d["nearest_area"][0]["areaName"][0]["value"], "temp": cur["temp_C"], "feels": cur["FeelsLikeC"],
        "desc": cur["weatherDesc"][0]["value"], "humidity": cur["humidity"], "wind": cur["windspeedKmph"], "days": days,
    }))
}

// ───────────────────────── phone (KDE Connect) ─────────────────────────

pub fn kdeconnect_devices() -> Value {
    if !command_available("kdeconnect-cli") {
        return json!({ "available": false, "devices": [] });
    }
    let text = command_output_t("kdeconnect-cli", &["-a", "--id-name-only"], 3000).unwrap_or_default();
    let devices: Vec<Value> = text
        .lines()
        .filter_map(|l| {
            let (id, name) = l.trim().split_once(' ')?;
            if !id.chars().all(|c| c.is_ascii_alphanumeric() || c == '_') {
                return None;
            }
            let path = format!("/modules/kdeconnect/devices/{id}/battery");
            let battery = command_output_t("gdbus", &["call", "--session", "--dest", "org.kde.kdeconnect", "--object-path", &path, "--method", "org.freedesktop.DBus.Properties.Get", "org.kde.kdeconnect.device.battery", "charge"], 1500)
                .and_then(|t| t.chars().filter(|c| c.is_ascii_digit()).collect::<String>().parse::<u64>().ok());
            Some(json!({ "id": id, "name": name, "battery": battery }))
        })
        .collect();
    json!({ "available": true, "devices": devices })
}

pub fn kdeconnect_ping(id: &str) -> Result<(), String> {
    status_action("kdeconnect-cli", &["-d", id, "--ping"])
}

pub fn kdeconnect_share(id: &str, file: &str) -> Result<(), String> {
    if !Path::new(file).is_file() {
        return Err("file not found".into());
    }
    status_action("kdeconnect-cli", &["-d", id, "--share", file])
}

// ───────────────────────── capture ─────────────────────────

pub fn pick_color() -> Result<String, String> {
    let (ok, text) = run_timeout("niri", &["msg", "pick-color"], Duration::from_secs(60)).ok_or("timed out")?;
    if !ok {
        return Err("colour picking cancelled".into());
    }
    if let Some(i) = text.find('#') {
        let h: String = text[i..].chars().take(7).collect();
        if h.len() == 7 {
            return Ok(h.to_lowercase());
        }
    }
    let nums: Vec<u8> = text.split(|c: char| !c.is_ascii_digit()).filter(|s| !s.is_empty()).filter_map(|s| s.parse::<u16>().ok()).filter(|n| *n <= 255).map(|n| n as u8).collect();
    if nums.len() >= 3 {
        return Ok(format!("#{:02x}{:02x}{:02x}", nums[0], nums[1], nums[2]));
    }
    Err("could not read the picked colour".into())
}

pub fn recording_status() -> Value {
    let active = std::process::Command::new("pgrep").args(["-x", "wf-recorder"]).stdout(std::process::Stdio::null()).status().map(|s| s.success()).unwrap_or(false);
    json!({ "recording": active, "available": command_available("wf-recorder") })
}

pub fn record_start(mode: &str, audio: bool) -> Result<String, String> {
    if !command_available("wf-recorder") {
        return Err("install wf-recorder to record the screen".into());
    }
    if recording_status()["recording"] == true {
        return Err("already recording".into());
    }
    let dir = home().join("Videos/Recordings");
    fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    let region = mode == "region";
    if region && !command_available("slurp") {
        return Err("install slurp to record a region".into());
    }
    let script = r#"f="$1/rec-$(date +%Y%m%d-%H%M%S).mp4"
a=""; [ "$2" = "1" ] && a="--audio"
if [ "$3" = "1" ]; then g=$(slurp) || exit 1; exec wf-recorder $a -g "$g" -f "$f"; else exec wf-recorder $a -f "$f"; fi"#;
    spawn_detached("sh", &["-c".into(), script.into(), "sh".into(), dir.to_string_lossy().into_owned(), if audio { "1" } else { "0" }.into(), if region { "1" } else { "0" }.into()])?;
    Ok(dir.to_string_lossy().into_owned())
}

pub fn record_stop() -> Result<(), String> {
    status_action("pkill", &["-INT", "-x", "wf-recorder"])
}

pub fn scan_qr() -> Result<String, String> {
    for t in ["slurp", "grim", "zbarimg"] {
        if !command_available(t) {
            return Err(format!("install {t} to scan QR codes"));
        }
    }
    let (ok, text) = run_timeout("sh", &["-c", "g=$(slurp) || exit 1; grim -g \"$g\" - | zbarimg -q --raw -"], Duration::from_secs(60)).ok_or("timed out")?;
    let t = text.trim().to_string();
    if ok && !t.is_empty() { Ok(t) } else { Err("no QR code found in the selection".into()) }
}

// ───────────────────────── theme export / packs / plugins ─────────────────────────

pub fn theme_export_extra(dir: &Path, hex: &str, on: &str) -> Result<(), String> {
    let w = |name: &str, text: String| fs::write(dir.join(name), text).map_err(|e| e.to_string());
    w("alacritty.toml", format!("# import from alacritty.toml:  general.import = [\"{}/alacritty.toml\"]\n[colors.cursor]\ncursor = \"{hex}\"\ntext = \"{on}\"\n\n[colors.selection]\nbackground = \"{hex}\"\ntext = \"{on}\"\n", dir.display()))?;
    w("vscode.json", json!({
        "workbench.colorCustomizations": {
            "focusBorder": hex, "button.background": hex, "button.foreground": on, "progressBar.background": hex,
            "activityBarBadge.background": hex, "activityBarBadge.foreground": on, "textLink.foreground": hex,
            "list.activeSelectionBackground": format!("{hex}55"), "editorCursor.foreground": hex,
        }
    }).to_string())
}

pub fn pack_read(file: &str) -> Result<Value, String> {
    let text = fs::read_to_string(file).map_err(|_| "cannot read the theme file".to_string())?;
    let v: Value = serde_json::from_str(&text).map_err(|_| "theme file is not valid JSON".to_string())?;
    if v.is_object() { Ok(v) } else { Err("theme file must be a JSON object".into()) }
}

pub fn packs(dir: &str) -> Value {
    let mut list: Vec<Value> = fs::read_dir(expand_home(dir))
        .map(|d| d.flatten().filter(|e| e.path().extension().map_or(false, |x| x == "mzmtheme")).map(|e| {
            let p = e.path();
            let meta = pack_read(&p.to_string_lossy()).unwrap_or(Value::Null);
            json!({ "path": p.to_string_lossy(), "name": meta["_name"].as_str().map(str::to_string).unwrap_or_else(|| p.file_stem().map(|s| s.to_string_lossy().into_owned()).unwrap_or_default()), "note": meta["_note"] })
        }).collect())
        .unwrap_or_default();
    list.sort_by_key(|v| v["name"].as_str().unwrap_or("").to_lowercase());
    Value::Array(list)
}

pub fn pack_export(dest: &str) -> Result<(), String> {
    let src = cfg_dir().join("settings.json");
    let mut v = pack_read(&src.to_string_lossy())?;
    if let Some(o) = v.as_object_mut() {
        o.insert("_name".into(), json!(Path::new(dest).file_stem().map(|s| s.to_string_lossy().into_owned()).unwrap_or_default()));
        o.remove("scenesJson");
    }
    let dest = if dest.ends_with(".mzmtheme") { dest.to_string() } else { format!("{dest}.mzmtheme") };
    fs::write(expand_home(&dest), serde_json::to_string_pretty(&v).unwrap_or_default()).map_err(|e| e.to_string())
}

pub fn plugins() -> Value {
    let dir = cfg_dir().join("plugins");
    let mut out = Vec::new();
    if let Ok(entries) = fs::read_dir(&dir) {
        for e in entries.flatten() {
            let p = e.path();
            let Ok(text) = fs::read_to_string(p.join("plugin.json")) else { continue };
            let Ok(meta) = serde_json::from_str::<Value>(&text) else { continue };
            let entry = meta["entry"].as_str().unwrap_or("plugin.qml");
            if entry.contains("..") || entry.starts_with('/') || !p.join(entry).is_file() {
                continue;
            }
            out.push(json!({ "id": e.file_name().to_string_lossy(), "name": meta["name"], "description": meta["description"],
                              "path": p.join(entry).to_string_lossy(), "width": meta["width"].as_u64().unwrap_or(240), "height": meta["height"].as_u64().unwrap_or(160) }));
        }
    }
    json!(out)
}

pub fn clip_prune(keep: &str) -> Result<(), String> {
    let keep: usize = keep.parse().map_err(|_| "invalid count".to_string())?;
    let dir = env::var_os("XDG_RUNTIME_DIR").map(PathBuf::from).unwrap_or_else(|| PathBuf::from("/tmp")).join("mzm-clip");
    let mut files: Vec<PathBuf> = fs::read_dir(&dir).map(|d| d.flatten().map(|e| e.path()).collect()).unwrap_or_default();
    files.sort();
    while files.len() > keep {
        let _ = fs::remove_file(files.remove(0));
    }
    Ok(())
}

#[allow(dead_code)]
pub fn unused() { let _ = command_output("true", &[]); }
