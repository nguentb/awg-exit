#!/usr/bin/env bash
# Independent monitoring install, including Docker and HTTPS proxy if absent.
set -Eeuo pipefail
cd "$(dirname "$0")/.."
[[ $EUID == 0 ]] || { echo 'Run with sudo'; exit 1; }
source /etc/os-release
[[ $ID == ubuntu && $VERSION_ID == 24.04 ]] || { echo 'Ubuntu 24.04 required'; exit 1; }
set -a; source .env; set +a
[[ $DOMAIN =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ && $DOMAIN != *example.com ]] || { echo 'Set a real DOMAIN'; exit 1; }
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ca-certificates curl python3
if ! command -v docker >/dev/null; then apt-get install -y docker.io docker-compose-v2; fi
docker compose version >/dev/null
systemctl enable --now docker
docker compose pull caddy
bash scripts/monitor.sh "$@"
