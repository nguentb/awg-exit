#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
cd "$(dirname "$0")/.."
source .env
mkdir -p backups
file="wg-$(date -u +%Y%m%dT%H%M%SZ).tar.gz"
trap 'docker compose start wg >/dev/null' EXIT
docker compose stop wg
docker run --rm --entrypoint tar -v awg-exit_wg_data:/data:ro \
  "${WG_IMAGE:-ghcr.io/wg-easy/wg-easy:14}" -czf - -C /data . > "backups/$file"
[[ -s backups/$file ]]
echo "Backup: backups/$file (private keys and peer data). Save .runtime/wg.env separately."
