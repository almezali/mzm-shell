<div align="center">

# mzm-shell

**A fast, beautiful glass desktop shell for [Niri](https://github.com/YaLTeR/niri) and experimental [Umbriel](https://github.com/noctalia-dev/umbriel) support — dock, launcher, quick settings, notifications and live dashboard in one cohesive package.**

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Quickshell](https://img.shields.io/badge/Quickshell-%E2%89%A5%200.2-7dd3fc)
![Compositor](https://img.shields.io/badge/compositor-Niri%20%7C%20Umbriel-a78bfa)
![Backend](https://img.shields.io/badge/backend-Rust-orange)

<!-- Add screenshots: docs/screenshot-dark.png, docs/screenshot-light.png -->

</div>

---

<img width="1366" height="768" alt="Screenshot from 2026-12-30 09-48-03" src="https://github.com/user-attachments/assets/2b449ac4-db13-4bbd-b256-d28b6bc9269c" />
<img width="1366" height="768" alt="Screenshot from 2026-12-30 09-51-17" src="https://github.com/user-attachments/assets/c8e189bb-b3ce-4c42-93bc-5d4ceba00be2" />
<img width="1366" height="768" alt="Screenshot from 2026-12-31 10-33-30" src="https://github.com/user-attachments/assets/2fa709c8-5192-4aa2-9730-3088b591ea98" />


## Why mzm-shell?

Most Niri setups stitch together a bar, a launcher, a notification daemon, an OSD and a handful of scripts. mzm-shell replaces that pile with **one shell that looks and behaves consistently**:

- **Everything included** – no mako/dunst, no separate launcher, no OSD script.
- **Light on resources** – one Rust process streams a single JSON snapshot per second; expensive probes (Wi-Fi, Bluetooth, disk) are cached; animations pause on low battery.
- **Hang-proof backend** – every probe has a timeout and slow tools (Wi-Fi, Bluetooth, disk) run on their own thread, so a stuck `bluetoothctl` or `nmcli` can never freeze the shell.
- **Reliable by design** – the backend auto-restarts, every action runs as its own process (nothing is dropped), missing tools disable only their own tile, and errors surface in the OSD instead of failing silently.
- **Niri-first, Umbriel-compatible** – shell panels, workspace/window snapshots and common compositor actions route through Niri IPC or Umbriel IPC; Niri-only config editing is hidden outside Niri. Umbriel support is new and should be considered experimental until tested in a live session.

## Features

| | |
|---|---|
| **Floating glass bar** | Put it **bottom, top, left or right** from Settings. Pinned + running apps, hover magnification, launch bounce, grouped windows, per-monitor filtering, workspace pills, system tray |
| **Launcher** | **App Library**: coloured category cards with live previews, a category rail and animated grid · fuzzy app search · inline calculator (`2+2*3`) · shell commands (`> htop`) · web search · pinned & recent apps · all-apps grid · confirmed power actions |
| **Quick settings** | Wi-Fi (scan, saved networks, password prompt, forget), keyboard layout switch, Bluetooth, airplane mode, night light, do-not-disturb, dark/light, volume & brightness sliders, power profiles, six accent colours |
| **Notifications** | Built-in daemon: toasts, history centre, action buttons, urgency, focus mode |
| **Media & calendar** | MPRIS player cards with progress and controls; month-navigable calendar |
| **Live dashboard** | Clock, CPU / RAM / disk / temperature rings, network sparkline, uptime — place it in any corner |
| **Wi-Fi panel** | Live network list, signal strength, one-click connect, inline password (with reveal), saved and hidden networks, disconnect / forget |
| **Wallpaper manager** | Thumbnail gallery, choose image/folder, shuffle, slideshow timer, fill/fit, smooth cross-fade — or the animated aurora |
| **Settings panel** | Appearance · Wallpapers · Dock & panels · Network · Sound · Display · Input · Niri · System health |
| **Clipboard history** | Search, pin, delete, pause recording — text kept in memory only (`Mod+Alt+V`) |
| **Multimedia keys** | Play / pause / next / previous / stop / mic-mute work with any MPRIS player — no `playerctl` needed; dock shows now-playing controls |
| **Niri control** | Gaps, borders, focus ring, focus-follows-mouse, keyboard languages & shortcuts, touchpad, mouse, animations… edited safely in `config.kdl` (validated, backed up, undoable) |
| **Network & audio** | IP/gateway/DNS details, saved networks, Bluetooth devices, switch output/input devices, microphone control |
| **Displays** | Per-monitor scale, rotation, resolution/refresh, VRR, on/off, night-light warmth |
| **Input** | Live keyboard-layout indicator in the dock (EN/AR…), click/scroll to switch, follows your Alt+Shift shortcut |
| **Icon themes** | Apps use your system icon theme (GTK/KDE/gsettings) or one you pick |
| **OSD** | Volume, brightness and error pill — triggered by keys, IPC or sliders |
| **Command palette** | One box for everything (`Mod+Alt+P`): actions, settings pages, windows, apps, `timer 10m`, `scene gaming`, `look neon`, `p project`, `ssh host`, `v clipboard`, `> command` |
| **Scenes** | Gaming, On battery, Night, Focus, Presentation — start automatically (a game window, unplugging, the evening) or by hand; settings are restored afterwards, even after a crash |
| **Dynamic island** | A pill that shows recording, a running timer, or the track that just started playing |
| **Capture studio** | Screenshots, screen / region recording (wf-recorder), QR scanner, colour picker |
| **Desktop widgets** | Movable notes, calendar, weather, now-playing — and drop-in **plugins** |
| **Idle & power** | Lock, monitors-off and suspend timers, keep-awake (caffeine), power profiles |
| **System monitor** | Busiest processes with safe end/force, listening ports |
| **Developer tools** | Git projects, SSH hosts, systemd services, Docker/Podman containers |
| **Clipboard 2.0** | History with images, OCR, snippets with variables, password-manager entries skipped, optional AI translate/summarize through *your own* command |
| **Network extras** | VPN toggle, Wi-Fi hotspot, Bluetooth battery levels, phone via KDE Connect, per-app volume mixer |
| **Theme packs & hooks** | Shareable `.mzmtheme` files, GTK / kitty / foot / alacritty / VS Code colour export, event hooks, per-monitor wallpapers |
| **Looks** | Five one-click looks (Frosted glass, Aurora, Neon night, Paper, Solid minimal) plus saveable **profiles** |
| **Transparency everywhere** | Separate opacity for the bar, menus & panels, launcher, settings window, notifications and OSD, with presets (Solid / Soft / Glass / Crystal) and an accent tint |
| **Smart accent** | Pick the accent colour from your wallpaper, sync it to Niri's focus ring, export it to GTK / kitty / foot; automatic dark-light and do-not-disturb schedules |
| **Window switcher** | `Alt+Tab` most-recently-used switcher with live icons |
| **Emoji picker** | Type `:` in the launcher — English and Arabic keywords |
| **Glass blur** | Compositor background blur behind the bar, panels and OSD — `mzm-shell blur on` (Quickshell ≥ 0.3, Niri ≥ 26.04), transparency slider, blur tuning in the Niri page |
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

- **Niri or Umbriel** and **Quickshell ≥ 0.2** (Qt 6.5+)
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
| Browse for wallpapers | `zenity` (or `kdialog` / `yad`) |
| Icons | an icon theme with symbolic icons (Adwaita, Papirus…) |

## Installation

```bash
git clone https://github.com/almezali/mzm-shell
cd mzm-shell
./install.sh
```

The installer builds the backend, installs it to `~/.local/bin/mzm-shell-backend`, and copies the shell to `~/.config/quickshell/mzm-shell`.

Run it (the launcher applies your icon theme first):

```bash
~/.local/bin/mzm-shell          # start
~/.local/bin/mzm-shell doctor   # verify audio, brightness, Wi-Fi…
~/.local/bin/mzm-shell build    # rebuild the backend from source if you ever need to
~/.local/bin/mzm-shell blur on  # enable background blur (checks Quickshell and Niri versions)
~/.local/bin/mzm-shell config validate   # check settings.json and your niri config
```

Autostart and key bindings go in `~/.config/niri/config.kdl` for Niri. For Umbriel, add `mzm-shell` to `general.autostart` in `~/.config/umbriel/config.toml` (or launch it from your session).

```kdl
spawn-sh-at-startup "$HOME/.local/bin/mzm-shell"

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
| Wi-Fi icon in the bar · `Mod+Alt+N` · Wi-Fi tile `›` | Wi-Fi panel — click a network to connect; new secured networks ask for the password inline |
| Dock keyboard badge (EN/AR) | Click or scroll to switch layout |
| Quick settings 🖼 / ⚙ | Wallpapers / Settings panel |
| Right-click the desktop | Wallpapers, settings, theme, accent, dashboard, terminal, reload |
| Dock 📋 button / `Mod+Alt+V` | Clipboard history (↑↓ Enter, Shift+Del removes) |
| Dock now-playing chip / media keys | Control the active player |
| `Mod+Alt+P` | Command palette |
| `Mod+Alt+C` | Capture tools |
| `Alt+Tab` | Window switcher — press again or `Tab` to move, `Enter` to switch, `Del` closes a window |
| Launcher: `:smile` | Emoji — Enter copies it |

### IPC commands

```bash
qs -c mzm-shell ipc call mzm <command>
```

`palette` · `capture` · `timer N` · `scene NAME` · `caffeine` · `widgetsEdit` · `record` · `switcher` · `toggleWifi` · `toggleClipboard` · `mediaPlayPause` · `mediaNext` · `mediaPrevious` · `mediaStop` · `micMute` · `toggleStart` · `search` · `toggleSettings` · `wallpapers` · `wallpaperNext` · `wallpaperPrev` · `wallpaperRandom` · `switchLayout` · `toggleQuick` · `toggleCenter` · `closeAll` · `toggleDnd` · `toggleTheme` · `volumeUp` · `volumeDown` · `volumeMute` · `brightnessUp` · `brightnessDown` · `lock` · `reload`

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
| `wallpaperDir` | `""` | Folder to scan (empty = Pictures, Wallpapers, system backgrounds) |
| `wallpaperFill` | `"crop"` | `crop` or `fit` |
| `slideshowMinutes` | `0` | Change wallpaper every N minutes (0 = off) |
| `iconTheme` | `""` | Icon theme id (empty = match system); restart the shell after changing |
| `opacityPanels` · `opacityLauncher` · `opacitySettings` · `opacityToasts` · `opacityOsd` | `0.96` | Per-surface opacity (`barOpacity` for the bar) |
| `blurBar` · `blurPanels` · `blurLauncher` · `blurSettings` · `blurOsd` · `glassTint` · `spotlight` | `true` · `0.06` · `true` | Blur per surface, accent tint, pointer spotlight |
| `accentMode` · `accentCustom` · `syncNiriAccent` · `exportThemes` | `"preset"` | `preset`/`wallpaper`/`custom`, Niri and GTK sync |
| `autoTheme` · `dndSchedule` | `"off"` · `false` | `off`/`sunset`/`custom`; DND hours |
| `barPosition` · `dashboardPosition` | `"bottom"` · `"top-left"` | `bottom`/`top`/`left`/`right` · `top-left`/`top-right`/`bottom-left`/`bottom-right` |
| `dockIconSize` · `barOpacity` · `magnify` | `30` · `0.88` · `true` | Dock size, bar transparency, hover magnification |
| `showWorkspaces` · `showSearch` · `showMedia` · `showClipboard` | `true` | Toggle dock parts |
| `clock24h` · `clockSeconds` | `true` · `false` | Clock format |
| `toastSeconds` · `nightTemp` | `6` · `3800` | Pop-up time, night-light temperature (K) |
| `dashboardRings` · `dashboardNetwork` · `clipboardEnabled` · `clipboardMax` | `true` · `true` · `true` · `60` | Dashboard parts, clipboard history |
| `pinned` | `["firefox", …]` | Desktop-file ids pinned to the dock |

Environment: `MZM_BACKEND=/path/to/mzm-shell-backend` overrides the backend location.

## Architecture

```
mzm-shell/
├── bin/mzm-shell       Launcher: icon-theme detection · start / restart / stop / doctor / ipc
├── backend/            Rust (serde_json only)
│   └── src/main.rs     `watch` streams 1 JSON snapshot/s · one command per action · doctor
├── shell/
│   ├── shell.qml       Entry point, per-monitor windows, IPC
│   ├── services/       Backend bridge · Settings · UI state · Notifications · Clock · Wallpapers
│   ├── common/         Theme tokens + reusable components
│   └── modules/        Wallpaper · Taskbar · StartMenu · QuickSettings
│                       NotificationCenter · SettingsPanel (+ settings/ pages) · Toasts · OSD
├── config/niri-binds.kdl
└── install.sh
```

The backend CLI is documented via `mzm-shell-backend --help`. Run its tests with `cargo test` inside `backend/`.

## Plugins

A plugin is a folder in `~/.config/mzm-shell/plugins/`:

```
my-widget/
├── plugin.json   {"name": "My widget", "entry": "plugin.qml", "width": 240, "height": 140}
└── plugin.qml    plain QtQuick; optional properties  accent  dark  textColor  are filled in for you
```

Plugins appear as movable desktop widgets (restart the shell to load new ones).

## Hooks

Settings › Scenes & automation › Hooks runs a command on `wallpaper-changed`, `theme-changed`, `scene-changed`, `timer-finished`, `recording-stopped` and `battery-low`. The command sees `$MZM_EVENT` and `$MZM_ARG`.

## Performance

- Panels are created in stages after start-up, and app lists are built on demand.
- The aurora wallpaper moves at ~10 fps; *Lightweight* look disables blur, animations and effects in one click.
- Event-driven updates from Niri are rate-limited to 4 per second.

## Troubleshooting

| Problem | Fix |
|---|---|
| The shell feels slow / `StatusNotifierWatcher … NoReply` in the log | An **old or hung Quickshell** is still running and holds the tray and notification services. Run `mzm-shell restart` (it stops every Quickshell first). Start the shell **only** from niri's autostart or `mzm-shell` — never both. Still slow? Settings › Appearance › Looks › *Lightweight*, or turn off *System tray* |
| Log: *Could not register notification server* | Another notification daemon (mako, dunst, swaync) or an **old Quickshell shell** is still running and owns notifications. Run `mzm-shell doctor`, stop it (`systemctl --user disable --now mako` / `pkill -x quickshell`) and restart |
| Log: *Could not load icon …* | Harmless: that app declares an icon your theme does not have. A lettered tile is shown instead. Start the shell with `mzm-shell` (not `qs -c`) so your icon theme is applied |
| Log: *Quickshell was built against Qt X but the system has Qt Y* | Rebuild the quickshell package after a Qt update (`paru -S quickshell --rebuild`) — otherwise crashes are likely |
| No blur after enabling | Blur needs Quickshell ≥ 0.3.0 and Niri ≥ 26.04 — run `mzm-shell blur status`. Windows must be semi-transparent: raise *Glass transparency* in Settings › Appearance |
| Dashboard shows `–`, buttons do nothing | The backend is not running. It must exist as `mzm-shell-backend` **inside the shell folder** (`~/.config/quickshell/mzm-shell/`) or in `~/.local/bin`; run `mzm-shell build` |
| Volume / brightness / Wi-Fi do nothing | Run `mzm-shell doctor` (or Settings › System). It names the missing tool: `wpctl`, `brightnessctl`, NetworkManager… |
| Banner: *backend not found* | Run `./install.sh`; the shell searches `$MZM_BACKEND`, `~/.local/bin`, `/usr/local/bin`, `/usr/bin`, `PATH` |
| No brightness slider | Desktop PCs / external monitors have no kernel backlight; install `brightnessctl` and the `ddcci` driver |
| Wi-Fi password rejected | The prompt reappears with the error; passwords are WPA 8+ characters |
| App icons look wrong | Pick a theme in Settings › Appearance, then `mzm-shell restart` |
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


