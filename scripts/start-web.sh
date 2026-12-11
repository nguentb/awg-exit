#!/usr/bin/env bash
# Start only website/reverse proxy; optional services are not dependencies here.
set -Eeuo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a
docker compose pull caddy
docker run --rm --network none -e DOMAIN -e ACME_EMAIL -v "$PWD/Caddyfile:/etc/caddy/Caddyfile:ro" "${CADDY_IMAGE:?}" caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
docker compose up -d --no-deps --force-recreate caddy
