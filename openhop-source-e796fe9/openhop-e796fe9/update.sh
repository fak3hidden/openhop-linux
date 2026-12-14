#!/usr/bin/env bash
# Update this source checkout and its Linux desktop installation.
set -euo pipefail
fail() { printf 'Update failed: %s\n' "$*" >&2; exit 1; }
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

[[ $(uname -s) == Linux ]] || fail 'this updater requires Linux.'
[[ $(id -u) != 0 ]] || fail 'run as your desktop user, not with sudo.'
command -v git >/dev/null || fail 'install git first.'
SRC=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
cd -- "$SRC"
ROOT=$(git rev-parse --show-toplevel) || fail 'run this from a Git clone, not a downloaded ZIP.'
BRANCH=$(git symbolic-ref --quiet --short HEAD) || fail 'checkout is detached; select your installation branch first.'
[[ -z $(git -C "$ROOT" status --porcelain) ]] || fail 'the checkout has local changes. Commit or stash them before updating.'
REMOTE=$(git config --get "branch.$BRANCH.remote" || true)
REF=$(git config --get "branch.$BRANCH.merge" || true)
if [[ -z "$REMOTE" || "$REMOTE" == '.' || -z "$REF" || "$REF" != refs/heads/* ]]; then
    REMOTE=origin
    REF="refs/heads/$BRANCH"
fi
git ls-remote --exit-code --heads "$REMOTE" "${REF#refs/heads/}" >/dev/null 2>&1 \
    || fail "branch ${REF#refs/heads/} does not exist on $REMOTE."
printf 'Updating %s from %s/%s. Openhop will close during the update.\n' "$BRANCH" "$REMOTE" "${REF#refs/heads/}"
if [[ -t 0 ]]; then
    read -r -p 'Continue? [y/N] ' ANSWER
    [[ "$ANSWER" == y || "$ANSWER" == Y ]] || exit 0
else
    fail 'run from a terminal so you can confirm the update.'
fi
git pull --ff-only "$REMOTE" "$REF"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/openhop"
# Close the running app first: a stale instance would keep showing old errors.
close_app_window
ACTIVE=()
if command -v systemctl >/dev/null; then
    for unit in openhop-keeper.service openhop-guard.service; do
        if systemctl --user is-active --quiet "$unit"; then
            ACTIVE+=("$unit")
        fi
    done
fi
restore_services() {
    local rc=$?
    trap - EXIT
    if (( ${#ACTIVE[@]} )); then
        if ! systemctl --user start "${ACTIVE[@]}"; then
            printf 'Could not restart Openhop helpers. Use Install / Repair in the app.\n' >&2
            rc=1
        fi
    fi
    exit "$rc"
}
trap restore_services EXIT
if (( ${#ACTIVE[@]} )); then
    systemctl --user stop "${ACTIVE[@]}"
fi
bash "$SRC/install-desktop.sh"
printf '\nUpdate complete. Reopen Openhop from your applications menu.\n'
