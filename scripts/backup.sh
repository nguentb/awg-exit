#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
cd "$(dirname "$0")/.."
source .env
mkdir -p backups
file="awg-$(date -u +%Y%m%dT%H%M%SZ).tar.gz"
# Stop the database writer for a consistent backup. Always restart on failure.
trap 'docker compose start awg >/dev/null' EXIT
docker compose stop awg
docker run --rm --entrypoint tar -v awg-exit_awg_data:/data:ro \
  "local/awg-exit:${WG_VERSION}-subpath1" -czf - -C /data . > "backups/$file"
[[ -s backups/$file ]]
echo "Backup: backups/$file (contains private keys and database; store securely)."
