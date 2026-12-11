#!/usr/bin/env bash
set -Eeuo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a
bash scripts/status.sh
node scripts/verify-wg-web.mjs
docker inspect --format '{{json .HostConfig.PortBindings}}' "$(docker compose ps -q wg)" | node -e 'let s="";process.stdin.on("data",d=>s+=d).on("end",()=>{if(JSON.parse(s)?.[(process.env.PORT||"51821")+"/tcp"])process.exit(1)})'
if [[ -f .runtime/monitor/initialized.json ]]; then
  node scripts/verify-monitor.mjs
fi
echo 'Verify a real WireGuard client handshake and Internet exit IP before production use.'
