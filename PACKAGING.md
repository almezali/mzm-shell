# Installing MZM Shell packages

The DEB, RPM and Arch archives carry a staging payload under
`/usr/share/mzm-shell` plus the `mzm-shell-install` command. The staging
location is internal to the package: the installer copies the application
into the home directory of the desktop user who runs it.

## 1. Install the package

- Debian / Ubuntu: `sudo apt install ./mzm-shell_*.deb`
- Fedora: `sudo dnf install ./mzm-shell-*.rpm`
- Arch Linux: `sudo pacman -U ./mzm-shell-*.pkg.tar.zst`

## 2. Install into your home directory

Run as your normal desktop user, without `sudo`:

```sh
mzm-shell-install
```

The installer creates this layout (the settings file is created by the shell
when it first runs; the package does not install an empty settings file):

```text
~/
├── .local/
│   └── bin/
│       ├── mzm-shell
│       └── mzm-shell-backend
└── .config/
    ├── quickshell/
    │   └── mzm-shell/
    │       ├── shell.qml
    │       ├── mzm-shell-backend
    │       ├── common/
    │       ├── modules/
    │       └── services/
    ├── mzm-shell/
    │   └── settings.json
    └── niri/
        └── config.kdl
```

The complete contents of the packaged `shell/` directory are copied directly
into `~/.config/quickshell/mzm-shell/`; no extra `shell/` directory is added.
The backend is installed in both locations shown above and remains executable.

The Niri example is copied to `~/.config/niri/config.kdl` only when no config
exists. An existing config is never replaced; when one exists, the example is
saved as `config.kdl.mzm-shell-example` if that filename is available.
Review and merge the example manually.

## 3. Runtime requirements

MZM Shell is designed for Niri and Quickshell (the `qs` command, version 0.2
or newer). These are not installed automatically.

Optional system utilities enable additional backend features such as network,
Bluetooth, brightness, audio and power controls.

Add this to your Niri config to start the shell with the session:

```kdl
spawn-sh-at-startup "$HOME/.local/bin/mzm-shell"
```

Start it manually with `mzm-shell`, then run `mzm-shell doctor` to inspect
backend capabilities.
