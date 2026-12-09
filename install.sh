#!/usr/bin/env bash
# Run on a fresh Ubuntu 24.04 VPS: sudo bash install.sh
set -Eeuo pipefail
umask 077
cd "$(dirname "$0")"
die() { echo "ERROR: $*" >&2; exit 1; }
[[ $EUID == 0 ]] || die 'Run with sudo bash install.sh'
[[ -f .env ]] || die 'Copy .env.example to .env and set DOMAIN, ACME_EMAIL, VPN_HOST.'
source /etc/os-release
[[ $ID == ubuntu && $VERSION_ID == 24.04 ]] || die 'This installer supports Ubuntu 24.04 only.'
set -a; source .env; set +a
: "${DOMAIN:?}" "${ACME_EMAIL:?}" "${VPN_HOST:?}" "${WG_VERSION:?}" "${WG_COMMIT:?}"
[[ $DOMAIN =~ ^[a-zA-Z0-9]([a-zA-Z0-9.-]*[a-zA-Z0-9])?$ && $DOMAIN == *.* && $DOMAIN != *example.com ]] || die 'Set a real DOMAIN.'
[[ $VPN_HOST =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ ]] || die 'VPN_HOST must be an IP or DNS name, without scheme or port.'
[[ $ACME_EMAIL =~ ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+$ ]] || die 'Invalid ACME_EMAIL.'
chmod 600 .env
# Fail before making host changes if the website export is incomplete.
node_check=0
if command -v node >/dev/null; then node scripts/check-site.mjs; node_check=1; fi
mkdir -p .runtime
chmod 700 .runtime
exec 9>.runtime/install.lock
flock -n 9 || die 'Another installer is running.'
if [[ ! -f .runtime/installed && ! -f .runtime/init.env ]]; then
  for p in 80 443; do
    [[ -z $(ss -H -ltn "sport = :$p") ]] || die "TCP/$p is occupied. This installer expects a fresh VPS."
  done
  [[ -z $(ss -H -lun 'sport = :443') ]] || die 'UDP/443 is occupied.'
  # Check all routes, including wider overlapping networks; ignore default route.
  python3 - <<'PY'
import ipaddress, json, subprocess
targets = [ipaddress.ip_network('10.6.6.0/24'), ipaddress.ip_network('172.30.66.0/24')]
routes = json.loads(subprocess.check_output(['ip', '-j', '-4', 'route', 'show', 'table', 'all']))
for row in routes:
    dst = row.get('dst', 'default')
    if dst == 'default': continue
    net = ipaddress.ip_network(dst, strict=False)
    if any(net.overlaps(t) for t in targets):
        raise SystemExit(f'Network overlap: {dst}. Do not install on this host unchanged.')
PY
fi
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ca-certificates curl git nodejs openssl python3 software-properties-common python3-launchpadlib gnupg2 "linux-headers-$(uname -r)"
if [[ $node_check == 0 ]]; then node scripts/check-site.mjs; fi
# Use Ubuntu-maintained Docker packages only when Docker is absent.
if ! command -v docker >/dev/null; then
  apt-get install -y docker.io docker-compose-v2
fi
docker compose version >/dev/null || die 'Install the Docker Compose v2 plugin for your existing Docker installation.'
systemctl enable --now docker
if ! modinfo amneziawg >/dev/null 2>&1; then
  # deb-src entries are needed by the official DKMS package on modern kernels.
  add-apt-repository -y -s ppa:amnezia/ppa
  if [[ -f /etc/apt/sources.list.d/ubuntu.sources ]]; then
    sed -i 's/^Types: deb$/Types: deb deb-src/' /etc/apt/sources.list.d/ubuntu.sources
  fi
  apt-get update
  apt-get install -y amneziawg
fi
modprobe amneziawg || die 'Cannot load AWG kernel module. Check DKMS/kernel/Secure Boot; no WireGuard fallback is used.'
printf 'amneziawg\n' > /etc/modules-load.d/awg-exit.conf
# Never flush host firewall or change SSH rules. Docker publishes only the three
# declared ports; cloud firewall/UFW must separately permit them (see README).
bash scripts/prepare.sh
docker run --rm --network none -e DOMAIN -e ACME_EMAIL -v "$PWD/Caddyfile:/etc/caddy/Caddyfile:ro" "${CADDY_IMAGE:?}" caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
if [[ ! -f .runtime/installed ]]; then
  # Refuse to initialize an existing database with potentially different CIDR.
  if [[ ! -f .runtime/init.env ]] && docker volume inspect awg-exit_awg_data >/dev/null 2>&1; then
    docker run --rm --entrypoint sh -v awg-exit_awg_data:/data:ro "local/awg-exit:${WG_VERSION}-subpath1" \
      -c 'test ! -s /data/wg-easy.db' || die 'Existing AWG database found. Do not overwrite it; inspect/restore the original deployment.'
  fi
  if [[ ! -f .runtime/init.env ]]; then
  password=$(openssl rand -hex 24)
  printf 'Username: admin\nPassword: %s\nPanel: https://%s/awg/\n' "$password" "$DOMAIN" > .runtime/credentials.txt
  printf 'INIT_ENABLED=true\nINIT_USERNAME=admin\nINIT_PASSWORD=%s\nINIT_HOST=%s\nINIT_PORT=443\nINIT_DNS=1.1.1.1,1.0.0.1\nINIT_IPV4_CIDR=10.6.6.0/24\nINIT_IPV6_CIDR=fd66:6:6::/64\nINIT_ALLOWED_IPS=0.0.0.0/0,::/0\n' "$password" "$VPN_HOST" > .runtime/init.env
  unset password
  fi
  cat > .runtime/init.yml <<'YAML'
services:
  awg:
    env_file:
      - .runtime/init.env
YAML
  docker compose -f compose.yml -f .runtime/init.yml up -d awg
  ready=0
  for ((i=0; i<90; i++)); do
    if docker compose exec -T awg sh -c 'test "$(awg show awg0 listen-port)" = 443 && ip -4 -o addr show dev awg0 | grep -q "10.6.6.1/24"' >/dev/null 2>&1; then
      ready=1; break
    fi
    sleep 2
  done
  [[ $ready == 1 ]] || die 'AWG did not start correctly. Inspect docker compose logs awg. Credentials and init files are retained for recovery.'
  docker compose exec -T awg node --input-type=module < scripts/verify-backend.mjs
  touch .runtime/installed
fi
# Recreate without INIT_* so the initial password is not retained in container env.
docker compose up -d --force-recreate awg
bash scripts/monitor.sh
rm -f .runtime/init.env .runtime/init.yml
bash scripts/status.sh
printf '\nPanel: https://%s/awg/\nInitial login: sudo cat .runtime/credentials.txt\nRun sudo bash scripts/verify.sh after DNS/TLS are ready.\n' "$DOMAIN"
printf 'Monitor: https://%s/monitor/\nMonitor login: sudo cat .runtime/monitor/credentials.txt\n' "$DOMAIN"
