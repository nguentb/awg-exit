#!/usr/bin/env bash
# Install at the canonical location on a fresh VPS.
set -Eeuo pipefail
[[ $EUID == 0 ]] || { echo 'Run: sudo bash setup.sh'; exit 1; }
root=$(cd "$(dirname "$0")" && pwd)
if [[ $root != /opt/wg-manager ]]; then
  command -v git >/dev/null || { apt-get update; apt-get install -y git; }
  if [[ -e /opt/wg-manager ]]; then
    echo 'Use the existing checkout: sudo bash /opt/wg-manager/setup.sh' >&2
    exit 1
  fi
  git clone --branch main https://github.com/nguentb/awg-exit.git /opt/wg-manager
  exec bash /opt/wg-manager/setup.sh
fi
install -d -m 755 /usr/local/bin
printf '#!/usr/bin/env bash\nexec bash %q "$@"\n' "$root/menu.sh" > /usr/local/bin/wg-manager
chmod 755 /usr/local/bin/wg-manager
printf 'Da cai chuong trinh: sudo wg-manager\nCap nhat script: sudo wg-manager update\nThu muc du lieu: %s\n' "$root"
