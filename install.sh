#!/usr/bin/env bash
# mzm-shell installer: builds the Rust backend and installs the Quickshell config.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
BIN_DIR="${HOME}/.local/bin"
QS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/mzm-shell"

if [[ "${1:-}" == "--uninstall" ]]; then
    rm -f "$BIN_DIR/mzm-shell-backend" "$BIN_DIR/mzm-shell"
    rm -rf "$QS_DIR"
    echo "Removed mzm-shell (settings in ~/.config/mzm-shell were kept)."
    exit 0
fi

command -v cargo >/dev/null || { echo "error: cargo not found (install rust: pacman -S rust)"; exit 1; }
command -v qs >/dev/null || echo "warning: 'qs' (Quickshell >= 0.2) not found in PATH"

echo "→ building backend"
HOST="$(rustc -vV | sed -n 's/^host: //p')"
if RUSTFLAGS="-C target-feature=+crt-static" cargo build --release --manifest-path "$ROOT/backend/Cargo.toml" --target "$HOST" 2>/dev/null; then
    BIN="$(ls "$ROOT"/backend/target/"$HOST"/release/mzm-shell-backend)"
else
    cargo build --release --manifest-path "$ROOT/backend/Cargo.toml"
    BIN="$ROOT/backend/target/release/mzm-shell-backend"
fi
install -Dm755 "$BIN" "$BIN_DIR/mzm-shell-backend"

echo "→ installing shell to $QS_DIR"
rm -rf "$QS_DIR"
mkdir -p "$QS_DIR"
cp -r "$ROOT/shell/." "$QS_DIR/"
install -Dm755 "$BIN" "$QS_DIR/mzm-shell-backend"   # the shell looks here first
mkdir -p "${HOME}/.config/mzm-shell"

echo "→ shell completions"
install -Dm644 "$ROOT/completions/mzm-shell.bash" "${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions/mzm-shell"
install -Dm644 "$ROOT/completions/_mzm-shell" "${XDG_DATA_HOME:-$HOME/.local/share}/zsh/site-functions/_mzm-shell"
install -Dm644 "$ROOT/completions/mzm-shell.fish" "${XDG_CONFIG_HOME:-$HOME/.config}/fish/completions/mzm-shell.fish"

echo "→ checking your system"
"$BIN_DIR/mzm-shell-backend" doctor --text || true

cat <<MSG

Done.
  Start:      $BIN_DIR/mzm-shell          (applies your icon theme)
  Restart:    $BIN_DIR/mzm-shell restart
  Health:     $BIN_DIR/mzm-shell doctor
  Niri:       spawn-sh-at-startup "\$HOME/.local/bin/mzm-shell"
  Umbriel:     add "mzm-shell" to general.autostart in ~/.config/umbriel/config.toml
  Blur:       $BIN_DIR/mzm-shell blur on     (Quickshell >= 0.3, Niri >= 26.04)
  Key binds:  config/niri-binds.kdl
MSG
