#!/usr/bin/env bash
set -Eeuo pipefail
cd "$(dirname "$0")/.."
source .env
bash scripts/status.sh
curl --fail --silent --show-error "https://$DOMAIN/" -o /dev/null
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
curl --fail --silent --show-error -L --max-redirs 5 "https://$DOMAIN/awg/" -o "$tmp/panel"
grep -q '/awg/_nuxt/' "$tmp/panel" || { echo 'Panel asset prefix is wrong'; exit 1; }
asset=$(grep -oE '/awg/_nuxt/[^" >]+\.js' "$tmp/panel" | head -1 || true)
[[ -n $asset ]] || { echo 'No panel JS asset found'; exit 1; }
curl --fail --silent --show-error "https://$DOMAIN$asset" -o /dev/null
code=$(curl --silent --show-error -o "$tmp/session" -w '%{http_code}' "https://$DOMAIN/awg/api/session")
[[ $code == 200 || $code == 401 ]] || { echo "Session API returned $code"; exit 1; }
grep -qi '<!doctype\|<html' "$tmp/session" && { echo 'API incorrectly returned HTML'; exit 1; }
[[ $(docker inspect --format '{{if index .HostConfig.PortBindings "51821/tcp"}}published{{else}}private{{end}}' "$(docker compose ps -q awg)") == private ]] || { echo 'Admin port is published unexpectedly'; exit 1; }
echo 'HTTPS, panel assets, session API, AWG port/subnet and private backend verified.'
if [[ -f .runtime/monitor/initialized.json ]]; then
  DOMAIN="$DOMAIN" node scripts/verify-monitor.mjs
  docker compose exec -T beszel /beszel health --url http://localhost:8090
  docker compose exec -T beszel-agent /agent health
fi
echo 'Now log in, enable 2FA, create a peer and verify handshake + Internet exit IP from a client.'
