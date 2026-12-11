#!/usr/bin/env bash
set -Eeuo pipefail
cd "$(dirname "$0")/.."
set -a; source .env; set +a
source scripts/bundle.env
arch=$(docker info --format '{{.Architecture}}')
case "$arch" in
  x86_64|amd64) arch=amd64 ;;
  aarch64|arm64) arch=arm64 ;;
  *) echo "Unsupported Docker architecture: $arch" >&2; exit 1 ;;
esac
revision=$(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$WG_LOCAL_IMAGE" 2>/dev/null || true)
if [[ $revision != "$WG_SOURCE_COMMIT" ]]; then
  cache=".build/bundles/$WG_BUNDLE_RELEASE/$arch"
  mkdir -p "$cache"
  asset="wg-easy-v14-linux-$arch.tar.gz"
  url="https://github.com/$WG_BUNDLE_REPO/releases/download/$WG_BUNDLE_RELEASE"
  if [[ ! -f $cache/$asset || ! -f $cache/$asset.sha256 ]]; then
    curl -fL --retry 3 "$url/$asset" -o "$cache/$asset.part"
    curl -fL --retry 3 "$url/$asset.sha256" -o "$cache/$asset.sha256.part"
    mv "$cache/$asset.part" "$cache/$asset"
    mv "$cache/$asset.sha256.part" "$cache/$asset.sha256"
  fi
  (cd "$cache" && sha256sum -c "$asset.sha256")
  docker load -i "$cache/$asset"
fi
test "$(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$WG_LOCAL_IMAGE")" = "$WG_SOURCE_COMMIT"
test "$(docker image inspect --format '{{.Architecture}}' "$WG_LOCAL_IMAGE")" = "$arch"
docker compose pull caddy
