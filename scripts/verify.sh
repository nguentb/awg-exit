#!/usr/bin/env bash
set -Eeuo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a
bash scripts/status.sh
node scripts/verify-wg-web.mjs
[[ $(docker inspect --format '{{if index .HostConfig.PortBindings "51821/tcp"}}published{{else}}private{{end}}' "$(docker compose ps -q wg)") == private ]]
if [[ -f .runtime/monitor/initialized.json ]]; then
  node scripts/verify-monitor.mjs
fi
echo 'Verify a real WireGuard client handshake and Internet exit IP before production use.'
