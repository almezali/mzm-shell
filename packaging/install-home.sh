#!/usr/bin/env bash
# Install the package's HOME-shaped tree into the invoking desktop user's HOME.
set -euo pipefail

if [[ "${EUID}" -eq 0 ]]; then
    echo "Run mzm-shell-install as your normal desktop user, without sudo." >&2
    exit 1
fi
: "${HOME:?HOME is not set}"

DATA_DIR="${MZM_SHELL_DATA_DIR:-/usr/share/mzm-shell}"
PAYLOAD_DIR="$DATA_DIR/payload"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BIN_DIR="$HOME/.local/bin"
QUICKSHELL_DIR="$CONFIG_HOME/quickshell/mzm-shell"
NIRI_DIR="$CONFIG_HOME/niri"

required=(
    "$PAYLOAD_DIR/.local/bin/mzm-shell"
    "$PAYLOAD_DIR/.local/bin/mzm-shell-backend"
    "$PAYLOAD_DIR/.config/quickshell/mzm-shell/shell.qml"
    "$PAYLOAD_DIR/.config/quickshell/mzm-shell/mzm-shell-backend"
    "$PAYLOAD_DIR/.config/niri/config.kdl"
)
for file in "${required[@]}"; do
    [[ -f "$file" ]] || {
        echo "Required packaged file is missing: $file" >&2
        exit 1
    }
done

mkdir -p "$BIN_DIR" "$QUICKSHELL_DIR"
install -Dm755 "$PAYLOAD_DIR/.local/bin/mzm-shell" "$BIN_DIR/mzm-shell"
install -Dm755 "$PAYLOAD_DIR/.local/bin/mzm-shell-backend" "$BIN_DIR/mzm-shell-backend"

# Install Quickshell files directly under the application directory.
cp -a "$PAYLOAD_DIR/.config/quickshell/mzm-shell/." "$QUICKSHELL_DIR/"

# Preserve existing user configuration; only add the packaged example if absent.
mkdir -p "$NIRI_DIR"
if [[ ! -e "$NIRI_DIR/config.kdl" ]]; then
    install -Dm644 "$PAYLOAD_DIR/.config/niri/config.kdl" "$NIRI_DIR/config.kdl"
    echo "Installed Niri example: $NIRI_DIR/config.kdl"
elif [[ ! -e "$NIRI_DIR/config.kdl.mzm-shell-example" ]]; then
    install -Dm644 "$PAYLOAD_DIR/.config/niri/config.kdl" "$NIRI_DIR/config.kdl.mzm-shell-example"
    echo "Preserved existing Niri config; example saved separately."
else
    echo "Preserved existing Niri config and existing example."
fi

test -x "$BIN_DIR/mzm-shell"
test -x "$BIN_DIR/mzm-shell-backend"
test -f "$QUICKSHELL_DIR/shell.qml"
test -x "$QUICKSHELL_DIR/mzm-shell-backend"
test -d "$QUICKSHELL_DIR/common"
test -d "$QUICKSHELL_DIR/modules"
test -d "$QUICKSHELL_DIR/services"

cat <<EOF

MZM Shell installed for $(id -un).

  Launcher:   $BIN_DIR/mzm-shell
  Backend:    $BIN_DIR/mzm-shell-backend
  Quickshell: $QUICKSHELL_DIR/
  Niri:       $NIRI_DIR/config.kdl

Start with:
  $BIN_DIR/mzm-shell

Check with:
  $BIN_DIR/mzm-shell doctor

Requirements: Niri and Quickshell (qs, version 0.2 or newer).
Optional system utilities enable additional controls.
EOF
