#!/usr/bin/env bash
# mzm-shell installer: builds the Rust backend and installs the Quickshell config.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
BIN_DIR="${HOME}/.local/bin"
QS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/mzm-shell"

if [[ "${1:-}" == "--uninstall" ]]; then
    rm -f "$BIN_DIR/mzm-shell-backend"
    rm -rf "$QS_DIR"
    echo "Removed mzm-shell (settings in ~/.config/mzm-shell were kept)."
    exit 0
fi

command -v cargo >/dev/null || { echo "error: cargo not found (install rust)"; exit 1; }
command -v qs >/dev/null || echo "warning: 'qs' (Quickshell >= 0.2) not found in PATH"

echo "→ building backend"
cargo build --release --manifest-path "$ROOT/backend/Cargo.toml"
install -Dm755 "$ROOT/backend/target/release/mzm-shell-backend" "$BIN_DIR/mzm-shell-backend"

echo "→ installing shell to $QS_DIR"
rm -rf "$QS_DIR"
mkdir -p "$QS_DIR"
cp -r "$ROOT/shell/." "$QS_DIR/"
mkdir -p "${HOME}/.config/mzm-shell"

cat <<MSG

Done. Start it with:   qs -c mzm-shell
Autostart in niri:     spawn-at-startup "qs" "-c" "mzm-shell"
Key bindings:          see config/niri-binds.kdl
(make sure ~/.local/bin exists; the shell calls $BIN_DIR/mzm-shell-backend)
MSG
