#!/usr/bin/env bash
# Copy the packaged application into the desktop user's HOME.
set -euo pipefail

if [[ "${EUID}" -eq 0 ]]; then
    echo "Run mzm-shell-install as your normal desktop user, without sudo." >&2
    exit 1
fi

: "${HOME:?HOME is not set}"
DATA_DIR="${MZM_SHELL_DATA_DIR:-/usr/share/mzm-shell}"
PAYLOAD="$DATA_DIR/payload"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BIN_DIR="$HOME/.local/bin"
QS_DIR="$CONFIG_HOME/quickshell/mzm-shell"
NIRI_DIR="$CONFIG_HOME/niri"

required=(
    "$PAYLOAD/.local/bin/mzm-shell"
    "$PAYLOAD/.local/bin/mzm-shell-backend"
    "$PAYLOAD/.config/quickshell/mzm-shell/shell.qml"
    "$PAYLOAD/.config/quickshell/mzm-shell/mzm-shell-backend"
    "$PAYLOAD/.config/niri/config.kdl"
)
for file in "${required[@]}"; do
    [[ -f "$file" ]] || {
        echo "Required packaged file is missing: $file" >&2
        exit 1
    }
done

install -Dm755 "$PAYLOAD/.local/bin/mzm-shell" "$BIN_DIR/mzm-shell"
install -Dm755 "$PAYLOAD/.local/bin/mzm-shell-backend" "$BIN_DIR/mzm-shell-backend"

mkdir -p "$QS_DIR" "$CONFIG_HOME/mzm-shell"
cp -a "$PAYLOAD/.config/quickshell/mzm-shell/." "$QS_DIR/"
install -Dm755 "$PAYLOAD/.config/quickshell/mzm-shell/mzm-shell-backend" "$QS_DIR/mzm-shell-backend"

mkdir -p "$NIRI_DIR"
if [[ ! -e "$NIRI_DIR/config.kdl" ]]; then
    install -Dm644 "$PAYLOAD/.config/niri/config.kdl" "$NIRI_DIR/config.kdl"
elif [[ ! -e "$NIRI_DIR/config.kdl.mzm-shell-example" ]]; then
    install -Dm644 "$PAYLOAD/.config/niri/config.kdl" "$NIRI_DIR/config.kdl.mzm-shell-example"
    echo "Existing Niri config preserved; example saved separately."
else
    echo "Existing Niri config and example preserved."
fi

test -x "$BIN_DIR/mzm-shell"
test -x "$BIN_DIR/mzm-shell-backend"
test -f "$QS_DIR/shell.qml"
test -x "$QS_DIR/mzm-shell-backend"
test -d "$QS_DIR/common"
test -d "$QS_DIR/modules"
test -d "$QS_DIR/services"

cat <<EOF

MZM Shell installed for $(id -un).

  Launcher:   $BIN_DIR/mzm-shell
  Backend:    $BIN_DIR/mzm-shell-backend
  Quickshell: $QS_DIR/
  Niri:       $NIRI_DIR/config.kdl

Start:  $BIN_DIR/mzm-shell
Check:  $BIN_DIR/mzm-shell doctor

Requirements: Niri and Quickshell (qs, version 0.2 or newer).
EOF
