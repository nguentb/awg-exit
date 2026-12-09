#!/usr/bin/env bash
# Install/update monitoring without rebuilding or restarting AWG.
set -Eeuo pipefail
umask 077
cd "$(dirname "$0")/.."
[[ $EUID == 0 || ${CI:-} == true ]] || { echo 'Run with sudo bash scripts/monitor.sh'; exit 1; }
[[ ${1:-} == '' || ${1:-} == --no-proxy ]] || { echo 'Usage: monitor.sh [--no-proxy]'; exit 1; }
set -a; source .env; set +a
: "${DOMAIN:?}" "${ACME_EMAIL:?}"
mkdir -p .runtime/monitor
chmod 700 .runtime .runtime/monitor
exec 8>.runtime/monitor/setup.lock
flock -n 8 || { echo 'Another monitor setup is running'; exit 1; }
docker compose pull beszel beszel-agent monitor-setup
if [[ ! -f .runtime/monitor/initialized.json ]]; then
  # Do not silently create credentials for an unrelated existing hub database.
  if [[ ! -f .runtime/monitor/auth.json ]]; then
    if docker volume inspect awg-exit_beszel_data >/dev/null 2>&1; then
      docker run --rm -v awg-exit_beszel_data:/data:ro --entrypoint node node:22-alpine \
        -e 'const fs=require("fs"); if(fs.existsSync("/data/data.db")) process.exit(1)' || {
          echo 'Existing Beszel database found without bootstrap state; refusing to overwrite it.' >&2; exit 1;
        }
    fi
    python3 - <<'PY'
import json, os, secrets
from pathlib import Path
root = Path('.runtime/monitor')
email = os.environ.get('MONITOR_EMAIL') or os.environ['ACME_EMAIL']
if any(c in email for c in '\r\n\'"$') or '@' not in email:
    raise SystemExit('Invalid monitor email')
password = secrets.token_hex(24)
(root/'auth.json').write_text(json.dumps(dict(email=email, password=password)))
(root/'init.env').write_text(f'USER_EMAIL={email}\nUSER_PASSWORD={password}\n')
(root/'credentials.txt').write_text(f'URL: https://{os.environ["DOMAIN"]}/monitor/\nEmail: {email}\nPassword: {password}\n')
PY
  fi
  cat > .runtime/monitor-init.yml <<'YAML'
services:
  beszel:
    env_file:
      - .runtime/monitor/init.env
YAML
  docker compose -f compose.yml -f .runtime/monitor-init.yml up -d --wait beszel
  docker compose run --rm --no-deps monitor-setup provision
  docker compose up -d --no-deps --force-recreate beszel-agent
  docker compose run --rm --no-deps monitor-setup verify
fi
# Drop initial account password from the hub container environment.
docker compose up -d --no-deps --force-recreate --wait beszel beszel-agent
rm -f .runtime/monitor/auth.json .runtime/monitor/init.env .runtime/monitor-init.yml
if [[ ${1:-} != --no-proxy ]]; then
  docker run --rm --network none -e DOMAIN -e ACME_EMAIL -v "$PWD/Caddyfile:/etc/caddy/Caddyfile:ro" "${CADDY_IMAGE:?}" caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
  docker compose up -d --no-deps --force-recreate caddy
fi
printf 'Beszel ready: https://%s/monitor/\nLogin: sudo cat .runtime/monitor/credentials.txt\n' "$DOMAIN"
