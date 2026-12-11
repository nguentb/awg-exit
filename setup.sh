#!/usr/bin/env bash
# Install the menu launcher; keep this checkout in its current location.
set -Eeuo pipefail
[[ $EUID == 0 ]] || { echo 'Run: sudo bash setup.sh'; exit 1; }
root=$(cd "$(dirname "$0")" && pwd)
install -d -m 755 /usr/local/bin
printf '#!/usr/bin/env bash\nexec bash %q "$@"\n' "$root/menu.sh" > /usr/local/bin/wg-manager
chmod 755 /usr/local/bin/wg-manager
printf 'Da cai chuong trinh: sudo wg-manager\nThu muc du lieu: %s\nKhong di chuyen/xoa thu muc nay.\n' "$root"
