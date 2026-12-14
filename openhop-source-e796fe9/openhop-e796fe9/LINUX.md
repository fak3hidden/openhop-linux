# Linux desktop (source installation)

Requires Python 3.10+, a graphical Linux desktop, and Cloudflare WARP
(`warp-cli`) installed and registered. Run as your normal user, not root.
A systemd user session is recommended for persistent background workers.

On Debian/Ubuntu, install the Python and Qt runtime dependencies first:

```sh
sudo apt install python3-venv libegl1 libgl1 libxkbcommon-x11-0 \
  libxcb-cursor0 libxcb-xinerama0 libnss3 libasound2t64
bash install-desktop.sh
```

The package names above target Ubuntu 24.04; on older Ubuntu/Debian releases
use `libasound2` instead of `libasound2t64`. Other distributions need the
equivalent Python venv and QtWebEngine system libraries. The installer uses
a private virtual environment and installs pywebview's Qt backend; it does
not install WARP or alter system packages, sudoers, or firewall rules.

Launch **openhop** from the application menu, or run:

```sh
"${XDG_DATA_HOME:-$HOME/.local/share}/openhop/bin/openhop"
```

Use **Install / Repair** in the app to configure the local proxy and helpers.
Open a new terminal to pick up the PATH entry. State and logs are under
`${XDG_DATA_HOME:-$HOME/.local/share}/openhop`. User services are
`openhop-keeper.service` and `openhop-guard.service`:

```sh
systemctl --user status openhop-keeper openhop-guard
journalctl --user -u openhop-keeper -u openhop-guard
```

Linux uses native window decorations and QtWebEngine rather than WebView2.
Tray support depends on the desktop environment; if unavailable the window
must remain visible. Windows-specific integrations (administrator firewall
prompts, clipboard utilities, desktop app patching, and executable automatic
updates) are not guaranteed on Linux. Update the source and rerun the desktop
installer to update the application. This port has offline regression coverage,
but still needs end-to-end validation on a real desktop with WARP.

The existing `install.sh` / `uninstall.sh` remain the **legacy shell-based CLI
installation**, using `opencode-unlimited-*` services. Do not install both
variants together. `uninstall.sh` does not remove the Python desktop install.
Before removing the desktop install, turn off protection and restore OpenCode's
normal connection in the app, then close it, disable/remove its two user
services, remove its menu/autostart entries, and remove the openhop data directory.

## Finding OpenCode Desktop (Pop!_OS / Gear Lever)

Openhop checks Linux application-menu entries in the XDG user/system data
locations, including Flatpak exports. This picks up Gear Lever's generated
launchers and their AppImage paths, even when the AppImage lives in a custom
folder. It preserves launcher arguments and paths containing spaces.

Without a menu entry, it also checks common installed executable locations and
executable OpenCode AppImages in `~/AppImages`, `~/Applications`, `~/Downloads`,
`~/.local/bin`, `~/.local/share/AppImage`, and `~/Desktop`. The AppImage does not
need “desktop” in its filename. For other locations, integrate the AppImage
using Gear Lever so it appears in your applications menu.

## Updating

Run from your source folder:

```sh
bash update.sh
```

The updater confirms before proceeding, pulls the current branch from its
upstream (or origin when none is configured), closes the running Openhop app so
the new code actually replaces the old copy, reruns the desktop installer, and
restarts only the Openhop user services that were already running. It keeps your settings and
WARP installation. Run as your normal user, not with sudo. A clean Git checkout
and a terminal are required; it will not discard edits, switch branches, or
merge divergent history. Reopen Openhop after the update finishes. Installation
is not transactional: if dependency installation fails, resolve the reported
error and rerun the updater.
