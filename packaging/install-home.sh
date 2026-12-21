#!/usr/bin/env bash
# Copy the packaged MZM Shell files into the invoking user's home directory.
set -euo pipefail

DATA_DIR="/usr/share/mzm-shell"
BIN_DIR="${HOME}/.local/bin"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
SHELL_DIR="$CONFIG_HOME/quickshell/mzm-shell"
NIRI_DIR="$CONFIG_HOME/niri"

[[ -d "$DATA_DIR/shell" ]] || {
    echo "MZM Shell package data not found at $DATA_DIR" >&2
    exit 1
}
[[ -x "$DATA_DIR/shell/mzm-shell-backend" ]] || {
    echo "The packaged mzm-shell-backend is missing or not executable." >&2
    exit 1
}

mkdir -p "$BIN_DIR" "$SHELL_DIR" "$CONFIG_HOME/mzm-shell"
install -Dm755 "$DATA_DIR/bin/mzm-shell" "$BIN_DIR/mzm-shell"
install -Dm755 "$DATA_DIR/shell/mzm-shell-backend" "$BIN_DIR/mzm-shell-backend"

# Keep the shell's complete QML tree in the user's Quickshell config directory.
cp -a "$DATA_DIR/shell/." "$SHELL_DIR/"
install -Dm755 "$DATA_DIR/shell/mzm-shell-backend" "$SHELL_DIR/mzm-shell-backend"

# Never overwrite an existing Niri config. Install the example as config.kdl
# only when no config exists; otherwise leave a clearly named merge candidate.
mkdir -p "$NIRI_DIR"
if [[ ! -e "$NIRI_DIR/config.kdl" ]]; then
    install -Dm644 "$DATA_DIR/config/config.kdl" "$NIRI_DIR/config.kdl"
    echo "Installed Niri example as: $NIRI_DIR/config.kdl"
else
    candidate="$NIRI_DIR/config.kdl.mzm-shell-example"
    if [[ ! -e "$candidate" ]]; then
        install -Dm644 "$DATA_DIR/config/config.kdl" "$candidate"
        echo "Existing Niri config preserved."
        echo "Example saved separately as: $candidate"
    else
        echo "Existing Niri config and example preserved."
    fi
fi

cat <<EOF

MZM Shell files installed for: $USER

Start:
  $BIN_DIR/mzm-shell

Health check:
  $BIN_DIR/mzm-shell doctor

Runtime requirements:
  - Niri
  - Quickshell (qs, version 0.2 or newer)

Optional system tools enable additional controls (Wi-Fi, Bluetooth,
brightness, audio and power features). They are not installed automatically.

To start MZM Shell with Niri, add this to your Niri config:
  spawn-sh-at-startup "$BIN_DIR/mzm-shell"

Review the example Niri config and merge its settings manually if you already
have a config.kdl. This installer never edits or replaces an existing config.
EOF
