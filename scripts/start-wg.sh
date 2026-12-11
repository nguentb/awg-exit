#!/usr/bin/env bash
# Shared by installer and Linux integration tests.
set -Eeuo pipefail
umask 077
cd "$(dirname "$0")/.."
set -a; source .env; set +a
source scripts/bundle.env
node scripts/init-wg.mjs
docker compose up -d --no-deps --wait wg
bash scripts/status.sh
node scripts/init-wg.mjs write
if [[ -n ${WG_PASSWORD:-} ]]; then
  export WG_PASSWORD
  docker compose exec -T -e WG_PASSWORD wg node --input-type=module < scripts/verify-wg-api.mjs
  unset WG_PASSWORD
fi
