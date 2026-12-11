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
: "${DOMAIN:?}" "${VPN_HOST:?}" "${ACME_EMAIL:?}"
export WG_PORT=${WG_PORT:-8443} WG_SUBNET=${WG_SUBNET:-10.6.6.0/24}
grep -q '^WG_PORT=' .env || printf '\nWG_PORT=%s\n' "$WG_PORT" >> .env
grep -q '^WG_SUBNET=' .env || printf 'WG_SUBNET=%s\n' "$WG_SUBNET" >> .env
[[ $DOMAIN =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ && $DOMAIN != *example.com ]] || die 'Set a real DOMAIN.'
[[ $VPN_HOST =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ ]] || die 'Invalid VPN_HOST.'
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
  [[ -z $(ss -H -lun "sport = :$WG_PORT") ]] || die "UDP/$WG_PORT is occupied."
  python3 - <<'PY'
import ipaddress, json, os, subprocess
target = ipaddress.ip_network(os.environ['WG_SUBNET'])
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
# New WireGuard is verified before retiring the legacy AWG service. Its data
# format and peers are deliberately not imported into v14.
legacy=$(docker ps -aq --filter label=com.docker.compose.project=awg-exit --filter label=com.docker.compose.service=awg)
for cid in $legacy; do
  backup_dir="backups/legacy-awg-$(date -u +%Y%m%dT%H%M%SZ)-${cid:0:12}"
  mkdir -p "$backup_dir"
  docker stop "$cid" >/dev/null
  if ! docker cp "$cid:/etc/wireguard" "$backup_dir/"; then
    docker start "$cid" >/dev/null
    die 'Legacy backup failed; old AWG restarted.'
  fi
  docker rm "$cid" >/dev/null
  echo "Legacy AWG removed; data backup: $backup_dir"
done
# Remove only the autoload file created by the previous installer. Do not purge
# shared packages, PPA entries, or volumes used by other applications.
if [[ -f /etc/modules-load.d/awg-exit.conf ]] && grep -qx amneziawg /etc/modules-load.d/awg-exit.conf; then
  rm /etc/modules-load.d/awg-exit.conf
fi
bash scripts/monitor.sh
printf '\nWireGuard panel: https://%s/wg/\nPassword: sudo cat .runtime/wg-credentials.txt\nOpen UDP/%s in your cloud firewall.\n' "$DOMAIN" "$WG_PORT"
