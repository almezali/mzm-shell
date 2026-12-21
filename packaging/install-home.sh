#!/usr/bin/env bash
# Install the packaged MZM Shell payload into the invoking desktop user's HOME.
set -euo pipefail

if [[ "${EUID}" -eq 0 ]]; then
    echo "Run mzm-shell-install as your normal desktop user, without sudo." >&2
    exit 1
fi
: "${HOME:?HOME is not set}"

DATA_DIR="${MZM_SHELL_DATA_DIR:-/usr/share/mzm-shell}"
BIN_DIR="$HOME/.local/bin"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
SHELL_DIR="$CONFIG_HOME/quickshell/mzm-shell"
NIRI_DIR="$CONFIG_HOME/niri"

for file in \
    "$DATA_DIR/bin/mzm-shell" \
    "$DATA_DIR/shell/mzm-shell-backend" \
    "$DATA_DIR/config/config.kdl"; do
    [[ -f "$file" ]] || {
        echo "Required packaged file is missing: $file" >&2
        exit 1
    }
done

mkdir -p "$BIN_DIR" "$SHELL_DIR" "$CONFIG_HOME/mzm-shell"

# Launcher and backend command available on PATH.
install -Dm755 "$DATA_DIR/bin/mzm-shell" "$BIN_DIR/mzm-shell"
install -Dm755 "$DATA_DIR/shell/mzm-shell-backend" "$BIN_DIR/mzm-shell-backend"

# Copy the contents of shell/ directly: do not create shell/shell/.
cp -a "$DATA_DIR/shell/." "$SHELL_DIR/"
# Keep the backend executable in the Quickshell config directory too.
install -Dm755 "$DATA_DIR/shell/mzm-shell-backend" "$SHELL_DIR/mzm-shell-backend"

# Preserve the user's Niri config. Only install the example when config.kdl
# does not exist; otherwise provide a separate merge candidate.
mkdir -p "$NIRI_DIR"
if [[ ! -e "$NIRI_DIR/config.kdl" ]]; then
    install -Dm644 "$DATA_DIR/config/config.kdl" "$NIRI_DIR/config.kdl"
    echo "Installed Niri example: $NIRI_DIR/config.kdl"
elif [[ ! -e "$NIRI_DIR/config.kdl.mzm-shell-example" ]]; then
    install -Dm644 "$DATA_DIR/config/config.kdl" "$NIRI_DIR/config.kdl.mzm-shell-example"
    echo "Preserved existing Niri config; example saved separately."
else
    echo "Preserved existing Niri config and existing example."
fi

# Validate the exact installed layout before reporting success.
test -x "$BIN_DIR/mzm-shell"
test -x "$BIN_DIR/mzm-shell-backend"
test -f "$SHELL_DIR/shell.qml"
test -x "$SHELL_DIR/mzm-shell-backend"
test -d "$SHELL_DIR/common"
test -d "$SHELL_DIR/modules"
test -d "$SHELL_DIR/services"

cat <<EOF

MZM Shell installed for $(id -un).

  Launcher: $BIN_DIR/mzm-shell
  Backend:  $BIN_DIR/mzm-shell-backend
  Quickshell: $SHELL_DIR/
  Settings: $CONFIG_HOME/mzm-shell/settings.json
  Niri:     $NIRI_DIR/config.kdl

Start with:
  $BIN_DIR/mzm-shell

Check with:
  $BIN_DIR/mzm-shell doctor

Requirements: Niri and Quickshell (qs, version 0.2 or newer).
Optional system utilities enable additional controls.
EOF
