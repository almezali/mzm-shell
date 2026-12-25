//! Safe, line-based editor for niri's `config.kdl`.
//!
//! Only a fixed list of well-known settings can be changed. Every change is
//! validated with `niri validate` (when available) before it replaces the
//! original, and a timestamped backup is kept so nothing can be lost.

use serde_json::{json, Map, Value};
use std::collections::HashMap;
use std::env;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::{SystemTime, UNIX_EPOCH};

#[derive(Clone, Copy, PartialEq)]
enum Kind {
    Flag,
    Int,
    Float,
    Text,
}

/// key → (kdl path, kind)
const KEYS: &[(&str, &[&str], Kind)] = &[
    ("gaps", &["layout", "gaps"], Kind::Int),
    ("focus-ring-width", &["layout", "focus-ring", "width"], Kind::Int),
    ("focus-ring-off", &["layout", "focus-ring", "off"], Kind::Flag),
    ("border-width", &["layout", "border", "width"], Kind::Int),
    ("border-off", &["layout", "border", "off"], Kind::Flag),
    ("always-center-single-column", &["layout", "always-center-single-column"], Kind::Flag),
    ("center-focused-column", &["layout", "center-focused-column"], Kind::Text),
    ("focus-follows-mouse", &["input", "focus-follows-mouse"], Kind::Flag),
    ("warp-mouse-to-focus", &["input", "warp-mouse-to-focus"], Kind::Flag),
    ("keyboard-layout", &["input", "keyboard", "xkb", "layout"], Kind::Text),
    ("keyboard-options", &["input", "keyboard", "xkb", "options"], Kind::Text),
    ("repeat-delay", &["input", "keyboard", "repeat-delay"], Kind::Int),
    ("repeat-rate", &["input", "keyboard", "repeat-rate"], Kind::Int),
    ("numlock", &["input", "keyboard", "numlock"], Kind::Flag),
    ("touchpad-tap", &["input", "touchpad", "tap"], Kind::Flag),
    ("touchpad-natural-scroll", &["input", "touchpad", "natural-scroll"], Kind::Flag),
    ("touchpad-dwt", &["input", "touchpad", "dwt"], Kind::Flag),
    ("touchpad-accel-speed", &["input", "touchpad", "accel-speed"], Kind::Float),
    ("mouse-accel-speed", &["input", "mouse", "accel-speed"], Kind::Float),
    ("mouse-accel-profile", &["input", "mouse", "accel-profile"], Kind::Text),
    ("mouse-natural-scroll", &["input", "mouse", "natural-scroll"], Kind::Flag),
    ("prefer-no-csd", &["prefer-no-csd"], Kind::Flag),
    ("animations-off", &["animations", "off"], Kind::Flag),
    ("focus-ring-active", &["layout", "focus-ring", "active-color"], Kind::Text),
    ("border-active", &["layout", "border", "active-color"], Kind::Text),
    ("blur-off", &["blur", "off"], Kind::Flag),
    ("blur-passes", &["blur", "passes"], Kind::Int),
    ("blur-offset", &["blur", "offset"], Kind::Float),
    ("blur-noise", &["blur", "noise"], Kind::Float),
    ("blur-saturation", &["blur", "saturation"], Kind::Float),
    ("skip-hotkey-overlay", &["hotkey-overlay", "skip-at-startup"], Kind::Flag),
    ("screenshot-path", &["screenshot-path"], Kind::Text),
];

// ───────────────────────── parsing ─────────────────────────

struct Node {
    idx: usize,
    path: Vec<String>,
    code: String,
    disabled: bool,
}

struct Parsed {
    nodes: Vec<Node>,
    blocks: HashMap<Vec<String>, (usize, usize)>,
}

fn split_comment(line: &str) -> (String, String) {
    let chars: Vec<char> = line.chars().collect();
    let (mut in_str, mut esc) = (false, false);
    for i in 0..chars.len() {
        let c = chars[i];
        if in_str {
            if esc { esc = false } else if c == '\\' { esc = true } else if c == '"' { in_str = false }
        } else if c == '"' {
            in_str = true;
        } else if c == '/' && chars.get(i + 1) == Some(&'/') {
            return (chars[..i].iter().collect(), chars[i..].iter().collect());
        }
    }
    (line.to_string(), String::new())
}

fn count_braces(code: &str) -> (usize, usize) {
    let (mut o, mut c, mut in_str, mut esc) = (0, 0, false, false);
    for ch in code.chars() {
        if in_str {
            if esc { esc = false } else if ch == '\\' { esc = true } else if ch == '"' { in_str = false }
        } else {
            match ch {
                '"' => in_str = true,
                '{' => o += 1,
                '}' => c += 1,
                _ => {}
            }
        }
    }
    (o, c)
}

fn first_token(code: &str) -> String {
    let t = code.trim_start();
    if let Some(rest) = t.strip_prefix('"') {
        let mut out = String::new();
        let mut esc = false;
        for ch in rest.chars() {
            if esc { out.push(ch); esc = false } else if ch == '\\' { esc = true } else if ch == '"' { break } else { out.push(ch) }
        }
        return out;
    }
    t.chars().take_while(|c| !c.is_whitespace() && !matches!(c, '{' | ';' | '}' | '=')).collect()
}

/// Everything after the node name, up to a `{` or `;` (the first argument is what we read).
fn first_arg(code: &str) -> Option<String> {
    let t = code.trim_start();
    let after = if let Some(rest) = t.strip_prefix('"') {
        let mut esc = false;
        let mut end = 0;
        for (i, ch) in rest.char_indices() {
            if esc { esc = false } else if ch == '\\' { esc = true } else if ch == '"' { end = i + 1; break }
        }
        &rest[end..]
    } else {
        let n = t.find(|c: char| c.is_whitespace() || matches!(c, '{' | ';')).unwrap_or(t.len());
        &t[n..]
    };
    let a = after.trim_start();
    if a.is_empty() || a.starts_with('{') || a.starts_with(';') || a.starts_with('}') {
        return None;
    }
    if let Some(rest) = a.strip_prefix('"') {
        let mut out = String::new();
        let mut esc = false;
        for ch in rest.chars() {
            if esc { out.push(ch); esc = false } else if ch == '\\' { esc = true } else if ch == '"' { break } else { out.push(ch) }
        }
        return Some(out);
    }
    Some(a.chars().take_while(|c| !c.is_whitespace() && !matches!(c, '{' | ';' | '}')).collect())
}

fn parse(lines: &[String]) -> Parsed {
    let mut nodes = Vec::new();
    let mut blocks: HashMap<Vec<String>, (usize, usize)> = HashMap::new();
    let mut stack: Vec<(String, usize)> = Vec::new();

    let pop = |stack: &mut Vec<(String, usize)>, blocks: &mut HashMap<Vec<String>, (usize, usize)>, at: usize| {
        if let Some((name, open)) = stack.pop() {
            let mut path: Vec<String> = stack.iter().map(|s| s.0.clone()).collect();
            path.push(name);
            if !path.iter().any(|p| p == "/-" || p == "?") && open != at {
                blocks.entry(path).or_insert((open, at));
            }
        }
    };

    for (idx, line) in lines.iter().enumerate() {
        let (code, _) = split_comment(line);
        let t = code.trim();
        if t.is_empty() {
            continue;
        }
        let (opens, closes) = count_braces(t);
        let (disabled, body) = match t.strip_prefix("/-") {
            Some(rest) => (true, rest.trim_start()),
            None => (false, t),
        };
        if body.starts_with('}') {
            for _ in 0..closes {
                pop(&mut stack, &mut blocks, idx);
            }
            continue;
        }
        let name = first_token(body);
        let inside_disabled = stack.iter().any(|(n, _)| n == "/-");
        let mut path: Vec<String> = stack.iter().map(|s| s.0.clone()).collect();
        path.push(name.clone());
        nodes.push(Node { idx, path, code: body.to_string(), disabled: disabled || inside_disabled });

        if opens > closes {
            stack.push((if disabled { "/-".into() } else { name }, idx));
            for _ in 1..(opens - closes) {
                stack.push(("?".into(), idx));
            }
        } else {
            for _ in 0..closes.saturating_sub(opens) {
                pop(&mut stack, &mut blocks, idx);
            }
        }
    }
    Parsed { nodes, blocks }
}

fn find<'a>(p: &'a Parsed, path: &[&str]) -> Option<&'a Node> {
    p.nodes.iter().find(|n| !n.disabled && n.path.len() == path.len() && n.path.iter().zip(path).all(|(a, b)| a == b))
}

fn indent_of(line: &str) -> String {
    line.chars().take_while(|c| c.is_whitespace()).collect()
}

// ───────────────────────── editing ─────────────────────────

fn insert_node(lines: &mut Vec<String>, path: &[&str], text: &str) -> Result<(), String> {
    let parent = &path[..path.len() - 1];
    if parent.is_empty() {
        lines.push(text.to_string());
        return Ok(());
    }
    let p = parse(lines);
    let key = |k: usize| -> Vec<String> { path[..k].iter().map(|s| s.to_string()).collect() };
    let mut k = parent.len();
    while k > 0 && !p.blocks.contains_key(&key(k)) {
        k -= 1;
    }
    // a missing level must not already exist as a one-line node
    if let Some(n) = (k..parent.len()).find_map(|i| find(&p, &path[..i + 1])) {
        let _ = n;
        return Err(format!("`{}` is written on one line in your config; edit it by hand", path[..k + 1].join(" › ")));
    }
    let (insert_at, base) = if k == 0 {
        (lines.len(), String::new())
    } else {
        let (open, close) = p.blocks[&key(k)];
        (close, format!("{}    ", indent_of(&lines[open])))
    };
    let mut block = Vec::new();
    let missing = &path[k..parent.len()];
    for (i, name) in missing.iter().enumerate() {
        block.push(format!("{}{}{} {{", base, "    ".repeat(i), name));
    }
    block.push(format!("{}{}{}", base, "    ".repeat(missing.len()), text));
    for i in (0..missing.len()).rev() {
        block.push(format!("{}{}}}", base, "    ".repeat(i)));
    }
    for (off, l) in block.into_iter().enumerate() {
        lines.insert(insert_at + off, l);
    }
    Ok(())
}

fn set_value(lines: &mut Vec<String>, path: &[&str], token: &str) -> Result<(), String> {
    let p = parse(lines);
    let name = *path.last().unwrap();
    if let Some(n) = find(&p, path) {
        let (code, comment) = split_comment(&lines[n.idx]);
        if count_braces(&code).0 > 0 {
            return Err(format!("`{name}` is a block in your config; edit it by hand"));
        }
        let indent = indent_of(&lines[n.idx]);
        let tail = if comment.is_empty() { String::new() } else { format!(" {}", comment.trim_end()) };
        lines[n.idx] = format!("{indent}{name} {token}{tail}");
        return Ok(());
    }
    insert_node(lines, path, &format!("{name} {token}"))
}

fn set_flag(lines: &mut Vec<String>, path: &[&str], on: bool) -> Result<(), String> {
    let p = parse(lines);
    let existing = find(&p, path).map(|n| (n.idx, n.code.clone()));
    match (existing, on) {
        (Some(_), true) | (None, false) => Ok(()),
        (Some((idx, code)), false) => {
            if count_braces(&code).0 > 0 {
                return Err("this option is a block in your config; edit it by hand".into());
            }
            lines.remove(idx);
            Ok(())
        }
        (None, true) => insert_node(lines, path, path.last().unwrap()),
    }
}

fn quote(s: &str) -> String {
    format!("\"{}\"", s.replace('\\', "\\\\").replace('"', "\\\""))
}

// ───────────────────────── files ─────────────────────────

pub fn config_path() -> PathBuf {
    if let Some(p) = env::var_os("NIRI_CONFIG") {
        return PathBuf::from(p);
    }
    let base = env::var_os("XDG_CONFIG_HOME")
        .map(PathBuf::from)
        .or_else(|| env::var_os("HOME").map(|h| PathBuf::from(h).join(".config")))
        .unwrap_or_default();
    base.join("niri/config.kdl")
}

fn real_path() -> PathBuf {
    let p = config_path();
    fs::canonicalize(&p).unwrap_or(p)
}

fn backup_dir() -> PathBuf {
    let base = env::var_os("XDG_CONFIG_HOME")
        .map(PathBuf::from)
        .or_else(|| env::var_os("HOME").map(|h| PathBuf::from(h).join(".config")))
        .unwrap_or_default();
    base.join("mzm-shell/backups")
}

fn read_lines(path: &Path) -> Result<Vec<String>, String> {
    let text = fs::read_to_string(path).map_err(|e| format!("cannot read {}: {e}", path.display()))?;
    Ok(text.lines().map(str::to_string).collect())
}

fn make_backup(path: &Path) -> Result<(), String> {
    let dir = backup_dir();
    fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    let stamp = SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0);
    fs::copy(path, dir.join(format!("niri-config-{stamp}.kdl"))).map_err(|e| e.to_string())?;
    // keep the 10 newest
    let mut all: Vec<PathBuf> = fs::read_dir(&dir).map_err(|e| e.to_string())?.flatten().map(|e| e.path()).collect();
    all.sort();
    while all.len() > 10 {
        let _ = fs::remove_file(all.remove(0));
    }
    Ok(())
}

pub fn validate_file(path: &Path) -> Result<(), String> {
    let out = match Command::new("niri").args(["validate", "-c"]).arg(path).stdin(Stdio::null()).output() {
        Ok(o) => o,
        Err(_) => return Ok(()), // niri not installed here: nothing to validate against
    };
    if out.status.success() {
        return Ok(());
    }
    let text = format!("{}{}", String::from_utf8_lossy(&out.stderr), String::from_utf8_lossy(&out.stdout));
    let msg: Vec<&str> = text.lines().map(str::trim).filter(|l| !l.is_empty() && !l.starts_with("at ")).take(3).collect();
    Err(format!("niri rejected the change: {}", msg.join(" ")))
}

fn write_validated(target: &Path, lines: &[String]) -> Result<(), String> {
    let tmp = target.with_extension("kdl.mzm-tmp");
    fs::write(&tmp, lines.join("\n") + "\n").map_err(|e| e.to_string())?;
    if let Err(e) = validate_file(&tmp) {
        let _ = fs::remove_file(&tmp);
        return Err(e);
    }
    fs::rename(&tmp, target).map_err(|e| e.to_string())
}

// ───────────────────────── public API ─────────────────────────

pub fn get_all() -> Value {
    let path = config_path();
    let lines = match read_lines(&path) {
        Ok(l) => l,
        Err(e) => return json!({ "ok": false, "error": e, "path": path.to_string_lossy() }),
    };
    let p = parse(&lines);
    let mut values = Map::new();
    for (key, kpath, kind) in KEYS {
        let node = find(&p, kpath);
        let v = match (kind, node) {
            (Kind::Flag, n) => json!(n.is_some()),
            (_, None) => Value::Null,
            (Kind::Int, Some(n)) => first_arg(&n.code).and_then(|a| a.parse::<i64>().ok()).map(|v| json!(v)).unwrap_or(Value::Null),
            (Kind::Float, Some(n)) => first_arg(&n.code).and_then(|a| a.parse::<f64>().ok()).map(|v| json!(v)).unwrap_or(Value::Null),
            (Kind::Text, Some(n)) => first_arg(&n.code).map(|v| json!(v)).unwrap_or(Value::Null),
        };
        values.insert(key.to_string(), v);
    }
    json!({ "ok": true, "path": path.to_string_lossy(), "values": values, "nonxray": find_block(&lines).is_some() })
}

pub fn set(key: &str, raw: &str) -> Result<(), String> {
    let (_, kpath, kind) = KEYS.iter().find(|k| k.0 == key).ok_or_else(|| format!("unknown setting `{key}`"))?;
    let target = real_path();
    let mut lines = read_lines(&target)?;
    match kind {
        Kind::Flag => set_flag(&mut lines, kpath, matches!(raw, "true" | "1" | "on" | "yes"))?,
        Kind::Int => {
            let v: i64 = raw.parse().map_err(|_| format!("`{raw}` is not a whole number"))?;
            set_value(&mut lines, kpath, &v.to_string())?
        }
        Kind::Float => {
            let v: f64 = raw.parse().map_err(|_| format!("`{raw}` is not a number"))?;
            set_value(&mut lines, kpath, &format!("{:.2}", v).trim_end_matches('0').trim_end_matches('.').to_string())?
        }
        Kind::Text => set_value(&mut lines, kpath, &quote(raw))?,
    }
    make_backup(&target)?;
    write_validated(&target, &lines)
}

// ───────────────────────── managed blocks ─────────────────────────

const NONXRAY_BEGIN: &str = "// >>> mzm-shell managed: non-xray blur";
const NONXRAY_END: &str = "// <<< mzm-shell managed";
const NONXRAY_BODY: &[&str] = &[
    "layer-rule {",
    "    match namespace=\"^mzm-shell:\"",
    "    background-effect {",
    "        xray false",
    "    }",
    "}",
];

fn find_block(lines: &[String]) -> Option<(usize, usize)> {
    let start = lines.iter().position(|l| l.trim() == NONXRAY_BEGIN)?;
    let end = lines[start..].iter().position(|l| l.trim() == NONXRAY_END)? + start;
    Some((start, end))
}

/// Add or remove the layer-rule that makes our panels blur the *windows* behind
/// them (instead of only the wallpaper).
pub fn set_nonxray(on: bool) -> Result<(), String> {
    let target = real_path();
    let mut lines = read_lines(&target)?;
    match (find_block(&lines), on) {
        (Some(_), true) | (None, false) => return Ok(()),
        (Some((a, b)), false) => {
            let from = if a > 0 && lines[a - 1].trim().is_empty() { a - 1 } else { a };
            lines.drain(from..=b);
        }
        (None, true) => {
            if lines.last().map_or(false, |l| !l.trim().is_empty()) {
                lines.push(String::new());
            }
            lines.push(NONXRAY_BEGIN.to_string());
            lines.extend(NONXRAY_BODY.iter().map(|s| s.to_string()));
            lines.push(NONXRAY_END.to_string());
        }
    }
    make_backup(&target)?;
    write_validated(&target, &lines)
}

pub fn validate() -> Result<(), String> {
    validate_file(&real_path())
}

pub fn restore_latest() -> Result<(), String> {
    let mut all: Vec<PathBuf> = fs::read_dir(backup_dir()).map_err(|_| "no backups yet".to_string())?.flatten().map(|e| e.path()).collect();
    all.sort();
    let latest = all.pop().ok_or("no backups yet")?;
    let target = real_path();
    let lines = read_lines(&latest)?;
    write_validated(&target, &lines)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn lines(s: &str) -> Vec<String> {
        s.lines().map(str::to_string).collect()
    }

    const SAMPLE: &str = "input {\n    keyboard {\n        xkb {\n            layout \"us,ara\" // two\n            options \"grp:alt_shift_toggle\"\n        }\n    }\n    touchpad {\n        // tap\n        natural-scroll\n    }\n}\nlayout {\n    gaps 16\n    focus-ring {\n        width 4\n    }\n}\n";

    #[test]
    fn reads_and_rewrites_values() {
        let mut l = lines(SAMPLE);
        let p = parse(&l);
        assert_eq!(first_arg(&find(&p, &["layout", "gaps"]).unwrap().code).as_deref(), Some("16"));
        assert_eq!(first_arg(&find(&p, &["input", "keyboard", "xkb", "layout"]).unwrap().code).as_deref(), Some("us,ara"));
        set_value(&mut l, &["layout", "gaps"], "24").unwrap();
        set_value(&mut l, &["input", "keyboard", "xkb", "layout"], "\"us,ara,fr\"").unwrap();
        let text = l.join("\n");
        assert!(text.contains("gaps 24") && text.contains("layout \"us,ara,fr\" // two"));
    }

    #[test]
    fn flags_insert_and_remove() {
        let mut l = lines(SAMPLE);
        set_flag(&mut l, &["input", "touchpad", "tap"], true).unwrap();
        set_flag(&mut l, &["input", "touchpad", "natural-scroll"], false).unwrap();
        let text = l.join("\n");
        assert!(text.contains("        tap") && !text.contains("\n        natural-scroll"));
    }

    #[test]
    fn creates_missing_blocks_and_stays_balanced() {
        let mut l = lines(SAMPLE);
        set_flag(&mut l, &["animations", "off"], true).unwrap();
        set_value(&mut l, &["input", "mouse", "accel-speed"], "0.3").unwrap();
        let text = l.join("\n");
        let (o, c) = count_braces(&text);
        assert_eq!(o, c);
        assert!(text.contains("animations {") && text.contains("mouse {") && text.contains("accel-speed 0.3"));
    }

    #[test]
    fn managed_block_roundtrip() {
        let mut l = lines(SAMPLE);
        l.push(String::new());
        l.push(NONXRAY_BEGIN.to_string());
        l.extend(NONXRAY_BODY.iter().map(|s| s.to_string()));
        l.push(NONXRAY_END.to_string());
        let (a, b) = find_block(&l).unwrap();
        l.drain(a..=b);
        assert!(find_block(&l).is_none());
        let (o, c) = count_braces(&l.join("\n"));
        assert_eq!(o, c);
    }

    #[test]
    fn commented_nodes_are_ignored() {
        let l = lines("layout {\n    // gaps 99\n    /- gaps 77\n    gaps 5\n}\n");
        let p = parse(&l);
        assert_eq!(first_arg(&find(&p, &["layout", "gaps"]).unwrap().code).as_deref(), Some("5"));
    }
}
