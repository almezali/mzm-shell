# Installing MZM Shell packages

The package archives install the application payload under `/usr/share/mzm-shell`
and provide the per-user installer `mzm-shell-install`. This avoids guessing
which desktop user should receive files during a privileged package transaction.

## 1. Install the package

Use the package manager for your distribution:

- Debian / Ubuntu: `sudo apt install ./mzm-shell_*.deb`
- Fedora: `sudo dnf install ./mzm-shell-*.rpm`
- Arch Linux: `sudo pacman -U ./mzm-shell-*.pkg.tar.zst`

## 2. Install into your home directory

Run this as your normal desktop user, without sudo:

```sh
mzm-shell-install
```

It installs:

- `~/.local/bin/mzm-shell`
- `~/.local/bin/mzm-shell-backend`
- `~/.config/quickshell/mzm-shell/`

The installer also creates `~/.config/niri/config.kdl` from the packaged
example only if that file does not already exist. If a Niri config already
exists, it is left untouched and the example is saved as
`config.kdl.mzm-shell-example` when that candidate filename is available.
Review and merge the example manually.

## 3. Runtime requirements

MZM Shell is designed for Niri and Quickshell (the `qs` command, Quickshell
0.2 or newer). These are not installed automatically by the MZM Shell package.

Optional system utilities enable additional backend features, such as network,
Bluetooth, brightness, audio and power controls.

Add this to your Niri config to start the shell with the session:

```kdl
spawn-sh-at-startup "$HOME/.local/bin/mzm-shell"
```

Then start it manually once with:

```sh
mzm-shell
```

Run `mzm-shell doctor` to inspect backend capabilities.
