#!/usr/bin/env bash
set -Eeuo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a
: "${WG_PORT:=8443}" "${WG_DEFAULT_ADDRESS:=10.0.8.x}"
docker compose ps
server_ip=${WG_DEFAULT_ADDRESS%x}1/24
docker compose exec -T -e EXPECTED_PORT="$WG_PORT" -e EXPECTED_ADDRESS="$server_ip" wg sh -ec '
  test "$(wg show wg0 listen-port)" = "$EXPECTED_PORT"
  ip -4 -o addr show dev wg0 | grep -Fq "$EXPECTED_ADDRESS"
  echo "Verified: standard WireGuard, UDP/$EXPECTED_PORT, $EXPECTED_ADDRESS"
  wg show wg0 latest-handshakes
'
echo "Public endpoint uses UDP/$WG_PORT"
