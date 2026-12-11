#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
cd "$(dirname "$0")"
if [[ $EUID != 0 && ${CI:-} != true ]]; then exec sudo bash "$0" "$@"; fi

validate() {
  local kind=$1 value=$2
  case "$kind" in
    domain) [[ $value =~ ^[A-Za-z0-9][A-Za-z0-9.-]*$ && $value == *.* && $value != *example.com ]] ;;
    host) [[ $value =~ ^[A-Za-z0-9][A-Za-z0-9.-]*$ ]] ;;
    email) [[ $value =~ ^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+$ ]] ;;
    port) [[ $value =~ ^[0-9]{1,5}$ ]] && ((10#$value >= 1 && 10#$value <= 65535)) ;;
    hash) [[ $value =~ ^\$2[aby]\$(0[4-9]|[12][0-9]|3[01])\$[./A-Za-z0-9]{53}$ ]] ;;
    address) python3 - "$value" <<'PY'
import ipaddress, sys
v = sys.argv[1]
try:
    n = ipaddress.ip_network(v[:-1]+'0/24') if v.endswith('.x') else None
    assert n and n.version == 4 and any(n.subnet_of(ipaddress.ip_network(p)) for p in ['10.0.0.0/8','172.16.0.0/12','192.168.0.0/16']) and str(n) != '172.30.66.0/24'
except (ValueError, AssertionError): sys.exit(1)
PY
      ;;
    dns) python3 - "$value" <<'PY'
import ipaddress, sys
try:
    assert sys.argv[1]
    for v in sys.argv[1].split(','): ipaddress.ip_address(v.strip())
except (ValueError, AssertionError): sys.exit(1)
PY
      ;;
    lang) [[ $value =~ ^[a-z]{2,3}(-[A-Za-z]+)?$ ]] ;;
    *) return 1 ;;
  esac
}

ask() {
  local key=$1 label=$2 kind=$3 value display
  display=${!key}
  [[ $kind != hash ]] || display='giu hash hien tai'
  while true; do
    if [[ $kind == hash ]]; then
      IFS= read -r -s -p "$label [$display]: " value || return 1
      printf '\n'
    else
      IFS= read -r -p "$label [$display]: " value || return 1
    fi
    value=${value:-${!key}}
    if validate "$kind" "$value"; then printf -v "$key" '%s' "$value"; return 0; fi
    echo 'Gia tri chua hop le. Vui long nhap lai (domain/email phai la thong tin that).'
  done
}

configure() {
  local component=$1 key
  if ! command -v python3 >/dev/null; then
    apt-get update && apt-get install -y python3 || return 1
  fi
  source .env.example
  [[ ! -f .env ]] || source .env
  MONITOR_EMAIL=${MONITOR_EMAIL:-$ACME_EMAIL}
  echo 'Enter de giu gia tri trong ngoac. Domain can tro DNS ve VPS de cap SSL.'
  ask DOMAIN 'Domain website/SSL' domain || return 1
  ask ACME_EMAIL 'Email cap/gia han SSL' email || return 1
  if [[ $component == wg ]]; then
    ask WG_HOST 'IP/domain VPN cho client' host || return 1
    ask WG_PORT 'Cong UDP VPN (cung cong trong config client)' port || return 1
    ask WG_DEFAULT_ADDRESS 'Dia chi VPN (dang 10.0.8.x)' address || return 1
    ask WG_DEFAULT_DNS 'DNS cho client (nhieu IP cach bang dau phay)' dns || return 1
    ask PORT 'Cong noi bo panel wg-easy' port || return 1
    ask LANG 'Ngon ngu panel' lang || return 1
    ask PASSWORD_HASH 'Hash bcrypt cua mat khau panel' hash || return 1
  else
    # On new setups, follow the SSL email just entered as the suggested login.
    [[ -f .runtime/monitor/initialized.json || -f .env ]] || MONITOR_EMAIL=$ACME_EMAIL
    ask MONITOR_EMAIL 'Email dang nhap Beszel' email || return 1
    if [[ -f .runtime/monitor/initialized.json ]]; then
      echo 'Beszel da ton tai: email/mat khau tai khoan hien co khong bi dat lai.'
    fi
  fi
  for key in DOMAIN ACME_EMAIL WG_HOST WG_PORT WG_DEFAULT_ADDRESS WG_DEFAULT_DNS PORT LANG PASSWORD_HASH CADDY_IMAGE BESZEL_VERSION MONITOR_EMAIL; do
    export "WGM_$key=${!key}"
  done
  python3 - <<'PY' || return 1
import os, shlex, tempfile
from pathlib import Path
p = Path('.env')
if p.exists():
    backup = Path('.runtime/env-backups')
    backup.mkdir(parents=True, exist_ok=True, mode=0o700)
    fd, name = tempfile.mkstemp(prefix='env-', dir=backup)
    with os.fdopen(fd,'w') as f: f.write(p.read_text())
keys = ['DOMAIN','ACME_EMAIL','WG_HOST','WG_PORT','WG_DEFAULT_ADDRESS','WG_DEFAULT_DNS','PORT','LANG','PASSWORD_HASH','CADDY_IMAGE','BESZEL_VERSION','MONITOR_EMAIL']
fd, name = tempfile.mkstemp(prefix='.env-', dir='.')
with os.fdopen(fd,'w') as f:
    for key in keys: f.write(key+'='+shlex.quote(os.environ['WGM_'+key])+'\n')
os.replace(name, p)
PY
  for key in DOMAIN ACME_EMAIL WG_HOST WG_PORT WG_DEFAULT_ADDRESS WG_DEFAULT_DNS PORT LANG PASSWORD_HASH CADDY_IMAGE BESZEL_VERSION MONITOR_EMAIL; do unset "WGM_$key"; done
  echo 'Da luu .env (quyen 600).'
}

configure_agent() {
  if ! command -v python3 >/dev/null; then apt-get update && apt-get install -y python3 || return 1; fi
  python3 scripts/agent-config.py
}

beszel_menu() {
  local selected
  while true; do
    printf '\n===== BESZEL =====\n1) Chi Hub\n2) Hub + Agent (Docker cung VPS)\n3) Chi Agent (binary/systemd)\n0) Quay lai\n'
    IFS= read -r -p 'Lua chon [0]: ' selected || return 0
    case "${selected:-0}" in
      1|2)
        if configure beszel; then
          local args=()
          [[ $selected != 1 ]] || args+=(--hub-only)
          if bash scripts/install-monitor.sh "${args[@]}"; then echo 'Da cai Beszel.'; else echo 'Cai Beszel that bai; xem loi o tren.'; fi
        else echo 'Da huy cau hinh.'; fi
        ;;
      3)
        if configure_agent; then
          if bash scripts/install-agent.sh; then echo 'Da cai agent binary.'; else echo 'Cai agent that bai; xem loi o tren.'; fi
        fi
        ;;
      0) return 0 ;;
      *) echo 'Chon 1, 2, 3 hoac 0.' ;;
    esac
  done
}

if [[ ${1:-} == update ]]; then
  [[ $# == 1 ]] || { echo 'Usage: wg-manager update'; exit 1; }
  exec bash scripts/update.sh
fi
if [[ ${1:-} == --configure-only ]]; then
  [[ ${2:-} == wg || ${2:-} == beszel || ${2:-} == agent ]] || { echo 'Usage: menu.sh --configure-only wg|beszel|agent'; exit 1; }
  if [[ $2 == agent ]]; then configure_agent; else configure "$2"; fi
  exit
fi
[[ $# == 0 ]] || { echo 'Usage: wg-manager [update]'; exit 1; }
while true; do
  printf '\n===== WIREGUARD MANAGER =====\n1) Cai dat wg-easy + website + SSL\n2) Cai dat Beszel\n3) Cap nhat script\n0) Thoat\n'
  IFS= read -r -p 'Lua chon [0]: ' choice || exit 0
  case "${choice:-0}" in
    1)
      if configure wg; then
        if bash install.sh; then echo 'Da cai wg-easy va website.'; else echo 'Cai dat that bai. Xem loi o tren; du lieu duoc giu nguyen.'; fi
      else echo 'Da huy cau hinh.'; fi
      ;;
    2)
      beszel_menu
      ;;
    3)
      if bash scripts/update.sh; then exec bash "$0"; fi
      ;;
    0) exit 0 ;;
    *) echo 'Chon 1, 2, 3 hoac 0.' ;;
  esac
done
