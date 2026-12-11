#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
cd "$(dirname "$0")"
die() { echo "ERROR: $*" >&2; exit 1; }
[[ $EUID == 0 ]] || die 'Run sudo bash install.sh'
[[ -f .env ]] || die 'Copy .env.example to .env first.'
source /etc/os-release
[[ $ID == ubuntu && $VERSION_ID == 24.04 ]] || die 'Ubuntu 24.04 required.'
set -a; source .env; set +a
: "${DOMAIN:?}" "${WG_HOST:?}" "${ACME_EMAIL:?}" "${PASSWORD_HASH:?}"
export WG_PORT=${WG_PORT:-51820} WG_CONFIG_PORT=${WG_CONFIG_PORT:-8443} WG_DEFAULT_ADDRESS=${WG_DEFAULT_ADDRESS:-10.0.8.x}
[[ $DOMAIN =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ && $DOMAIN != *example.com ]] || die 'Set a real DOMAIN.'
[[ $WG_HOST =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ ]] || die 'Invalid WG_HOST.'
[[ $ACME_EMAIL =~ ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+$ ]] || die 'Invalid ACME_EMAIL.'
chmod 600 .env
mkdir -p .runtime backups
chmod 700 .runtime backups
exec 9>.runtime/install.lock
flock -n 9 || die 'Installer already running.'
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ca-certificates curl git nodejs python3 wireguard-tools
node scripts/check-site.mjs
node scripts/init-wg.mjs
if [[ ! -f .runtime/wg-state.json ]]; then
  [[ -z $(ss -H -lun "sport = :$WG_CONFIG_PORT") ]] || die "UDP/$WG_CONFIG_PORT is occupied."
  python3 - <<'PY'
import ipaddress, json, os, subprocess
target = ipaddress.ip_network(os.environ['WG_DEFAULT_ADDRESS'].replace('.x','.0/24'))
for row in json.loads(subprocess.check_output(['ip','-j','-4','route','show','table','all'])):
    dst = row.get('dst','default')
    if dst != 'default' and ipaddress.ip_network(dst,strict=False).overlaps(target):
        raise SystemExit('Subnet overlaps host route: '+dst)
PY
fi
if ! command -v docker >/dev/null; then apt-get install -y docker.io docker-compose-v2; fi
docker compose version >/dev/null || die 'Docker Compose v2 required (2.24+).'
systemctl enable --now docker
modprobe wireguard || die 'WireGuard kernel module unavailable.'
bash scripts/prepare.sh
bash scripts/start-wg.sh
bash scripts/monitor.sh
printf '\nWireGuard panel: https://%s/wg/\nUse the password matching PASSWORD_HASH in .env.\nOpen UDP/%s in your cloud firewall.\n' "$DOMAIN" "$WG_CONFIG_PORT"
