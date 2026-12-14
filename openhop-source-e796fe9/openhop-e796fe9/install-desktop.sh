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
# Close any open openhop window so the next launch picks up the update: the old
# window would keep running the old code and keep showing old errors. Background
# workers (--worker keeper/guard) must keep running.
close_app_window() {
    local pid cmd
    command -v pgrep >/dev/null || return 0
    for pid in $(pgrep -f openhop_app 2>/dev/null || true); do
        [[ "$pid" =~ ^[0-9]+$ ]] || continue
        [[ "$pid" == "$$" || "$pid" == "$PPID" ]] && continue
        cmd=$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null || true)
        case "$cmd" in
            *python*openhop_app*--worker*|*python*openhop_app*--lane*|*python*openhop_app*--hop*|*python*openhop_app*--doctor*|*python*openhop_app*--firewall*)
                continue ;;
            *python*openhop_app*)
                kill "$pid" 2>/dev/null || true ;;
        esac
    done
    sleep 1
}

close_app_window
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
