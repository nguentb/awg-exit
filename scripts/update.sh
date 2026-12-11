#!/usr/bin/env bash
# Update program files only: never restart services or rewrite user config.
set -Eeuo pipefail
[[ $EUID == 0 || ${CI:-} == true ]] || { echo 'Run: sudo wg-manager update'; exit 1; }
cd "$(dirname "$0")/.."
[[ -d .git ]] || { echo 'Installation is not a Git checkout.' >&2; exit 1; }
origin=$(git config --get remote.origin.url)
[[ $origin == https://github.com/nguentb/awg-exit.git || $origin == git@github.com:nguentb/awg-exit.git ]] || {
  echo 'Unexpected repository origin; update stopped.' >&2; exit 1;
}
[[ $(git branch --show-current) == main ]] || { echo 'Update requires branch main.' >&2; exit 1; }
git diff --quiet && git diff --cached --quiet || {
  echo 'Program files have local changes. Update stopped; no files overwritten.' >&2; exit 1;
}
mkdir -p .runtime/monitor
chmod 700 .runtime
exec 7>.runtime/update.lock
exec 8>.runtime/install.lock
exec 9>.runtime/monitor/setup.lock
flock -n 7 && flock -n 8 && flock -n 9 || {
  echo 'Another installation/update is running. Try again after it finishes.' >&2; exit 1;
}
git pull --ff-only origin main
printf 'Da cap nhat script (%s).\n.env, peer, khoa va dich vu duoc giu nguyen.\nMo menu: sudo wg-manager\n' "$(git rev-parse --short HEAD)"
