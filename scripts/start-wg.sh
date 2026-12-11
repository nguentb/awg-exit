#!/usr/bin/env bash
# Shared by installer and Linux integration tests.
set -Eeuo pipefail
umask 077
cd "$(dirname "$0")/.."
set -a; source .env; set +a
source scripts/bundle.env
node scripts/init-wg.mjs
if [[ ! -f .runtime/wg.env ]]; then
  docker run --rm -i --pull never --network none --entrypoint node "$WG_LOCAL_IMAGE" \
    -e 'const fs=require("fs"); const bcrypt=require("bcryptjs"); console.log(bcrypt.hashSync(fs.readFileSync(0,"utf8").trim(),12));' \
    < .runtime/wg-password.tmp > .runtime/wg-hash.tmp
  node scripts/init-wg.mjs write
  rm -f .runtime/wg-hash.tmp
fi
docker compose up -d --no-deps --wait wg
bash scripts/status.sh
if [[ -f .runtime/wg-password.tmp ]]; then
  export WG_PASSWORD
  WG_PASSWORD=$(cat .runtime/wg-password.tmp)
  docker compose exec -T -e WG_PASSWORD wg node --input-type=module < scripts/verify-wg-api.mjs
  unset WG_PASSWORD
  rm -f .runtime/wg-password.tmp
fi
