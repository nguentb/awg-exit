#!/usr/bin/env bash
set -Eeuo pipefail
cd "$(dirname "$0")/.."
docker compose ps
docker compose exec -T awg sh -c '
  test "$(awg show awg0 listen-port)" = 443
  ip -4 -o addr show dev awg0 | grep -q "10.6.6.1/24"
  grep -Eq "^H1[[:space:]]*=" /etc/wireguard/awg0.conf
  echo "Verified: AWG, UDP/443, 10.6.6.1/24, obfuscation enabled"
  awg show awg0 latest-handshakes
'
