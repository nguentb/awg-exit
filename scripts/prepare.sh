#!/usr/bin/env bash
set -Eeuo pipefail
cd "$(dirname "$0")/.."
[[ -f .env ]] || { echo 'Copy .env.example to .env first.' >&2; exit 1; }
set -a; source .env; set +a
: "${WG_VERSION:?}" "${WG_COMMIT:?}"
[[ $WG_VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $WG_COMMIT =~ ^[a-f0-9]{40}$ ]] || exit 1
mkdir -p .build
if [[ ! -d .build/wg-easy/.git ]]; then
  git clone --depth 1 --branch "v$WG_VERSION" https://github.com/wg-easy/wg-easy.git .build/wg-easy
fi
[[ $(git -C .build/wg-easy rev-parse HEAD) == "$WG_COMMIT" ]] || {
  echo 'Upstream commit mismatch. Use a fresh checkout/build directory for a version change.' >&2; exit 1;
}
if [[ ! -f .build/wg-easy/.subpath-patched ]]; then
  node scripts/patch-upstream.mjs .build/wg-easy
  touch .build/wg-easy/.subpath-patched
fi
node scripts/patch-header-compat.mjs .build/wg-easy
docker compose build awg
docker compose pull caddy
