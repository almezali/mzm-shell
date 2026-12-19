<div align="center">

# mzm-shell

**A fast, beautiful glass desktop shell for [Niri](https://github.com/YaLTeR/niri) — dock, launcher, quick settings, notifications and live dashboard in one cohesive package.**

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Quickshell](https://img.shields.io/badge/Quickshell-%E2%89%A5%200.2-7dd3fc)
![Compositor](https://img.shields.io/badge/compositor-Niri-a78bfa)
![Backend](https://img.shields.io/badge/backend-Rust-orange)

<!-- Add screenshots: docs/screenshot-dark.png, docs/screenshot-light.png -->

</div>

---

<img width="1366" height="768" alt="Screenshot from 2026-12-19 22-39-28" src="https://github.com/user-attachments/assets/939e92e9-1ca1-41ca-89a1-6ca1eb5a5611" />
<img width="1366" height="768" alt="Screenshot from 2026-12-19 22-40-06" src="https://github.com/user-attachments/assets/495cbabc-7eeb-4711-b6f6-2bac35fd71b4" />
<img width="1366" height="768" alt="Screenshot from 2026-12-19 22-40-52" src="https://github.com/user-attachments/assets/ccc7bafa-4f88-4cae-9b40-57fe6b77747d" />


## Why mzm-shell?

Most Niri setups stitch together a bar, a launcher, a notification daemon, an OSD and a handful of scripts. mzm-shell replaces that pile with **one shell that looks and behaves consistently**:

- **Everything included** – no mako/dunst, no separate launcher, no OSD script.
- **Light on resources** – one Rust process streams a single JSON snapshot per second; expensive probes (Wi-Fi, Bluetooth, disk) are cached; animations pause on low battery.
- **Reliable by design** – the backend auto-restarts, every action runs as its own process (nothing is dropped), missing tools disable only their own tile, and errors surface in the OSD instead of failing silently.
- **Made for Niri** – per-monitor docks, real workspace and window data, focus by window id.

## Features

| | |
|---|---|
| **Floating glass dock** | Pinned + running apps, hover magnification, launch bounce, grouped windows, per-monitor filtering, workspace pills, system tray |
| **Launcher** | Fuzzy app search · inline calculator (`2+2*3`) · shell commands (`> htop`) · web search · pinned & recent apps · all-apps grid · confirmed power actions |
| **Quick settings** | Wi-Fi (network list + connect), Bluetooth, airplane mode, night light, do-not-disturb, dark/light, volume & brightness sliders, power profiles, six accent colours |
| **Notifications** | Built-in daemon: toasts, history centre, action buttons, urgency, focus mode |
| **Media & calendar** | MPRIS player cards with progress and controls; month-navigable calendar |
| **Live dashboard** | Clock, CPU / RAM / disk / temperature rings, network sparkline, uptime |
| **Wallpaper** | Animated aurora, or any image of your choice |
| **OSD** | Volume, brightness and error pill — triggered by keys, IPC or sliders |
| **Theming** | Dark/light with smooth transitions, accent colours, *reduce motion* switch, settings hot-reload |

## How it compares

| | mzm-shell | Waybar + extras | eww / AGS widgets | Large all-in-one Quickshell configs |
|---|---|---|---|---|
| Bar / dock | ✅ | ✅ | build it yourself | ✅ |
| Launcher, notifications, OSD, quick settings | ✅ included | separate tools | build it yourself | ✅ |
| Niri-first (per-output windows & workspaces) | ✅ | partial | via scripts | often Hyprland-first |
| Setup effort | `./install.sh` | many configs | a lot of code | moderate |
| Customisation depth | moderate (JSON + QML) | high (CSS/JSON) | unlimited | high |

mzm-shell favours a polished, ready-to-use experience over unlimited configurability. If you want to hand-build every pixel, a widget toolkit is a better fit.

## Requirements

- **Niri** and **Quickshell ≥ 0.2** (Qt 6.5+)
- **Rust** toolchain (build time only)
- Recommended tools (each is optional — the matching feature is simply disabled if missing):

| Feature | Tool |
|---|---|
| Volume | `wpctl` (PipeWire/WirePlumber) |
| Brightness | `brightnessctl` or sysfs backlight |
| Wi-Fi / Bluetooth | `nmcli`, `bluetoothctl` |
| Power profiles | `powerprofilesctl` |
| Night light | `gammastep` or `wlsunset` |
| Calculator copy | `wl-copy` |
| Icons | an icon theme with symbolic icons (Adwaita, Papirus…) |

## Installation

```bash
git clone https://github.com/almezali/mzm-shell
cd mzm-shell
./install.sh
```

The installer builds the backend, installs it to `~/.local/bin/mzm-shell-backend`, and copies the shell to `~/.config/quickshell/mzm-shell`.

Run it:

```bash
qs -c mzm-shell
```

Autostart and key bindings go in `~/.config/niri/config.kdl`:

```kdl
spawn-at-startup "qs" "-c" "mzm-shell"

binds {
    Mod+Space { spawn "qs" "-c" "mzm-shell" "ipc" "call" "mzm" "search"; }
    Mod+A     { spawn "qs" "-c" "mzm-shell" "ipc" "call" "mzm" "toggleQuick"; }
    Mod+N     { spawn "qs" "-c" "mzm-shell" "ipc" "call" "mzm" "toggleCenter"; }
    XF86AudioRaiseVolume allow-when-locked=true { spawn "qs" "-c" "mzm-shell" "ipc" "call" "mzm" "volumeUp"; }
    // …full list in config/niri-binds.kdl
}
```

> If you use another wallpaper daemon (e.g. `awww-daemon`), disable it — mzm-shell draws its own wallpaper.

Uninstall: `./install.sh --uninstall` (your settings are kept).

## Usage

| Action | Result |
|---|---|
| Click the logo / `Mod+Space` | Open the launcher and type immediately |
| `↑` `↓` `Enter` `Esc` | Navigate, launch, clear / close |
| Dock — left / middle / right click | Focus or launch · close window · pin / unpin |
| Scroll on workspace pills | Previous / next workspace |
| Scroll on status icons | Change volume |
| Right-click the Wi-Fi tile | Show available networks |
| Right-click the desktop | Theme, accent, dashboard, terminal, reload |

### IPC commands

```bash
qs -c mzm-shell ipc call mzm <command>
```

`toggleStart` · `search` · `toggleQuick` · `toggleCenter` · `closeAll` · `toggleDnd` · `toggleTheme` · `volumeUp` · `volumeDown` · `volumeMute` · `brightnessUp` · `brightnessDown` · `lock` · `reload`

## Configuration

Settings live in `~/.config/mzm-shell/settings.json` and apply instantly when saved:

| Key | Default | Description |
|---|---|---|
| `darkMode` | `true` | Dark or light theme |
| `accentName` | `"sky"` | `sky` `violet` `rose` `emerald` `amber` `coral` |
| `wallpaper` | `""` | Absolute path to an image (empty = aurora) |
| `animatedWallpaper` | `true` | Animate the aurora |
| `reduceMotion` | `false` | Disable UI animations |
| `showDashboard` | `true` | Desktop clock & system rings |
| `terminal` | `"foot"` | Terminal used by menus |
| `pinned` | `["firefox", …]` | Desktop-file ids pinned to the dock |

Environment: `MZM_BACKEND=/path/to/mzm-shell-backend` overrides the backend location.

## Architecture

```
mzm-shell/
├── backend/            Rust (serde_json only)
│   └── src/main.rs     `watch` streams 1 JSON snapshot/s · one command per action
├── shell/
│   ├── shell.qml       Entry point, per-monitor windows, IPC
│   ├── services/       Backend bridge · Settings · UI state · Notifications · Clock
│   ├── common/         Theme tokens + reusable components
│   └── modules/        Wallpaper · Taskbar · StartMenu · QuickSettings
│                       NotificationCenter · Toasts · OSD
├── config/niri-binds.kdl
└── install.sh
```

The backend CLI is documented via `mzm-shell-backend --help`. Run its tests with `cargo test` inside `backend/`.

## Troubleshooting

| Problem | Fix |
|---|---|
| Banner: *backend not found* | Run `./install.sh`; check `~/.local/bin/mzm-shell-backend` exists |
| Icons show as plain symbols | Install an icon theme with symbolic icons (`adwaita-icon-theme`) |
| A tile is greyed out | The related tool is missing — see [Requirements](#requirements) |
| Key bindings do nothing | Quickshell must be running; IPC needs `qs -c mzm-shell` to match the name you started |
| Wallpaper hidden | Disable other wallpaper daemons |

## Roadmap

- [ ] Event-driven Niri updates (event stream instead of polling)
- [ ] Per-app notification grouping
- [ ] Screenshots and a theme gallery
- [ ] Packaging for Arch (AUR), Fedora and Debian

## Contributing

Issues and pull requests are welcome. Please run `cargo test` and keep QML free of `qmllint` syntax errors before opening a PR.

## License

[MIT](LICENSE) © almezali

<div align="center">

`#Linux` `#Niri` `#Quickshell` `#Wayland` `#Rust` `#QML` `#OpenSource` `#Rice`

</div>
