#!/usr/bin/env bash
# Install the current Python desktop app without changing system packages or WARP.
set -euo pipefail
[[ $(uname -s) == Linux ]] || { echo 'This installer requires Linux.' >&2; exit 1; }
[[ $(id -u) != 0 ]] || { echo 'Run as your desktop user, not root.' >&2; exit 1; }
SRC=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/openhop"
command -v python3 >/dev/null || { echo 'Install Python 3.10+ and its venv package first.' >&2; exit 1; }
python3 -c 'import sys; assert sys.version_info >= (3, 10), "Python 3.10+ required"'
command -v warp-cli >/dev/null || { echo 'Install Cloudflare WARP and accept its terms before continuing.' >&2; exit 1; }
# Close a running copy first: the launcher signals the existing window, so a
# stale instance would keep running (and showing old errors) after the update.
pkill -f "$DEST/venv/bin/python3 -m openhop_app" 2>/dev/null || true
mkdir -p "$DEST/app" "$DEST/scripts"
python3 -m venv "$DEST/venv"
"$DEST/venv/bin/python" -m pip install --upgrade pip
"$DEST/venv/bin/python" -m pip install -r "$SRC/requirements.txt"
cp -R "$SRC/src/." "$DEST/app/"
cp "$SRC/src/"*.py "$DEST/scripts/"
PYTHONPATH="$DEST/app" "$DEST/venv/bin/python" - <<'PY'
import shutil
from pathlib import Path
import ouc_linux as linux
linux.write_shims()
linux.write_menu_entry()
linux.update_shell_path(True)
PY
ICON="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/256x256/apps"
mkdir -p "$ICON"
cp "$SRC/assets/brand/openhop-icon-256.png" "$ICON/openhop.png"
printf '\nInstalled. Launch: %s/bin/openhop\nOpen a new terminal for PATH changes.\n' "$DEST"
echo 'In the app, use Install / Repair to configure the connection and background workers.'
