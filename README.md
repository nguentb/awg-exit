# AWG exit + RetroStream

Bộ cài cho **VPS Ubuntu 24.04 mới**, có public IPv4, kernel hỗ trợ DKMS.

- Website HTML: `https://DOMAIN/`, TCP/443; TCP/80 phục vụ ACME và chuyển HTTPS.
- Panel wg-easy: `https://DOMAIN/awg/`, qua HTTPS, không cần SSH tunnel.
- AmneziaWG: **UDP/443**, **10.6.6.0/24**, server **10.6.6.1**, peer từ .2.
- Cổng và subnet được truyền qua `INIT_*` **trước lần chạy đầu tiên**.
- Backend panel không publish TCP/51821. Caddy tắt HTTP/3.
- Beszel hub + local agent: `https://DOMAIN/monitor/`, không mở thêm cổng.
- wg-easy **15.5.0**, bản stable mới nhất đã kiểm tra ngày 09/12/2026; Caddy 2.11.9.

## Trạng thái website

Đã đóng gói bản đầy đủ từ `D:\fake site\html`, gồm HTML đã sửa, JS, CSS gốc,
ảnh, favicon và game SVG. HTML trùng khớp bản `retrostream-edit` trong workspace.
Chạy `node scripts/check-site.mjs` để kiểm tra tham chiếu tài nguyên cục bộ.
Bộ cài dừng trước khi triển khai nếu thiếu file. Font Google vẫn là tài nguyên ngoài.

## Push lên GitHub

Chạy PowerShell **trong thư mục này**, sau khi bổ sung tài nguyên web:

```powershell
git init -b main
git add .
git commit -m "Add AWG exit deployment"
git remote add origin https://github.com/nguentb/awg-exit.git
git push -u origin main
```

`.env`, `.runtime`, backup và source build không được commit. Không chạy `git add -f`
cho các thư mục này. Repository: https://github.com/nguentb/awg-exit (public, clone không cần đăng nhập).

## Cài trên VPS

Trỏ DNS A của DOMAIN trực tiếp về VPS. Nếu dùng Cloudflare, để **DNS only**.
VPN_HOST có thể dùng IP hoặc một hostname DNS-only riêng. Chỉ tạo AAAA nếu IPv6
public thực sự hoạt động. Mở security group/firewall cho TCP/80, TCP/443, UDP/443
và giữ nguyên cổng SSH đang dùng. Script không tự sửa/flush firewall host.
Docker có thể đi ngoài chính sách UFW; chỉ các cổng được liệt kê trong compose
được publish. Không thêm port 51821.

```bash
sudo apt-get update
sudo apt-get install -y git
git clone https://github.com/nguentb/awg-exit.git awg-exit
cd awg-exit
cp .env.example .env
nano .env
sudo bash install.sh
sudo cat .runtime/credentials.txt
sudo bash scripts/verify.sh
```

Sửa `DOMAIN`, `VPN_HOST`, `ACME_EMAIL` trong `.env`. File này là cấu hình shell
do quản trị viên tin cậy tạo, không chạy file cấu hình nhận từ nguồn không tin cậy.
Mật khẩu admin ngẫu nhiên được tạo trên VPS; không nằm trong Git. Đăng nhập
`https://DOMAIN/awg/`, bật 2FA, rồi xóa `.runtime/credentials.txt` sau khi lưu mật
khẩu vào password manager.

Bộ cài tải source **wg-easy chính chủ** theo tag và kiểm tra commit cố định, áp
patch `/awg/`, build image tại VPS. Cần đủ RAM/disk cho Node build và DKMS
(khuyến nghị 4 GB RAM trở lên). Cài kernel module bằng PPA Amnezia chính thức;
không tự reboot hoặc nâng toàn bộ hệ thống. Nếu Secure Boot/kernel gây lỗi
modprobe, script dừng và không fallback sang WireGuard thường.

## Panel dưới /awg/

Upstream dùng nhiều URL `/api/...` tuyệt đối. `scripts/patch-upstream.mjs` thêm
Nuxt baseURL `/awg/`, sửa URL API/download, redirect phía server và cookie path.
Caddy chuyển nguyên prefix tới Nuxt, không strip prefix. Đây là bản build có
patch nhỏ, **không phải image nguyên bản có sẵn hỗ trợ subpath**. OAuth không
được bật/cấu hình trong bộ cài.

## Kiểm tra trước khi dùng thật

`verify.sh` kiểm tra HTTPS, HTML panel, tải JS, session API, cổng/subnet AWG và
panel không publish port riêng. Vẫn cần thử bằng trình duyệt: đăng nhập, reload
`/awg/`, bật 2FA, tạo/xóa peer, tải config/QR và one-time link.

Từ một máy khác, import config vào client AmneziaWG tương thích, kiểm tra
handshake, DNS, IP public đầu ra, mất kết nối VPN và reboot VPS. Đừng dùng client
WireGuard thường. Server mặc định IPv4-only; config gồm `::/0` nhằm tránh IPv6
đi thẳng, nhưng **cần bật kill switch/chặn IPv6 trên client và kiểm tra thực tế**,
đặc biệt nếu ứng dụng tự bỏ route IPv6 khi không có địa chỉ IPv6 tunnel.

Gói UDP không hợp lệ thường bị AWG bỏ im lặng. Cookie reply với một số gói có
MAC hợp lệ dưới tải là hành vi giao thức; không cam kết mọi probe đều im lặng.

## Vận hành và backup

### Beszel giám sát chính VPS

Cài mới tự triển khai **Beszel 0.21.2**, gồm hub và agent trên cùng server.
Với `DOMAIN=vpn.dotmain.com`, giao diện ở `https://vpn.dotmain.com/monitor/`.
Caddy dùng cùng chứng chỉ HTTPS sẵn có và chuyển WebSocket nếu cần.

Hub không publish port 8090. Agent dùng host network để đo mạng thật nhưng chỉ
lắng nghe Unix socket chia sẻ với hub; không mở TCP/45876. Agent đọc Docker socket
để lấy chỉ số container; `CONTAINER_DETAILS=false` trên hub tắt xem inspect/log
container qua giao diện. Docker socket là quyền truy cập nhạy cảm kể cả khi bind
read-only; chỉ cấp tài khoản monitor cho người quản trị tin cậy.

Bộ cài tự tạo admin riêng bằng `MONITOR_EMAIL` (mặc định `ACME_EMAIL`) và mật khẩu
ngẫu nhiên, tự thêm local system và đợi agent online. Tài khoản này độc lập với
wg-easy. Xem bằng:

```bash
sudo cat .runtime/monitor/credentials.txt
```

Lưu mật khẩu rồi xóa file credentials nếu muốn. Không xóa phần còn lại của
`.runtime/monitor`: có public key, token ghép agent và trạng thái cài đặt. Chúng
không nằm trong Git. Mật khẩu bootstrap được loại khỏi environment hub sau khi
ghép xong. Có thể đổi mật khẩu trong Beszel; lần cập nhật sau không đặt lại nó.

**Thêm vào VPS đã cài** mà không build/restart AWG:

```bash
cd ~/awg-exit # hoặc thư mục repo thực tế
git pull --ff-only
sudo bash scripts/monitor.sh
sudo cat .runtime/monitor/credentials.txt
```

Không bắt buộc thêm biến mới vào `.env` cũ. Script tái tạo Caddy để nhận route
`/monitor/`, gây gián đoạn web ngắn; kết nối AWG giữ nguyên. Dùng `--no-proxy` chỉ
cho kiểm thử hoặc khi bạn tự quản lý reverse proxy. Nếu bootstrap lỗi, giữ nguyên
`.runtime/monitor` và chạy lại script để tiếp tục. Nếu hub đã có database riêng
không thuộc bộ cài, script từ chối khởi tạo đè.

Dữ liệu Beszel lưu trong volume `awg-exit_beszel_data`, khóa/trạng thái agent
trong `awg-exit_beszel_agent_data`. `backup.sh` hiện chỉ backup AWG; muốn backup
monitoring cần sao lưu hai volume Beszel và `.runtime/monitor` riêng khi hub/agent
đã dừng. Không dùng `docker compose down -v` vì sẽ xóa cả dữ liệu AWG và Beszel.

Theo dõi tình trạng:

```bash
sudo docker compose ps beszel beszel-agent
sudo docker compose logs --tail 100 beszel beszel-agent
```

Tham khảo: https://beszel.dev/guide/reverse-proxy và
https://beszel.dev/guide/getting-started .

### AWG

```bash
sudo bash scripts/status.sh
sudo docker compose logs --tail 100 awg caddy
sudo bash scripts/backup.sh
sudo docker compose stop            # dừng, giữ nguyên dữ liệu
sudo docker compose start
```

Backup tạm dừng AWG để sao chép database nhất quán; client sẽ gián đoạn ngắn.
Backup chứa database, khóa server/peer; không đưa lên repo public. Chứng chỉ
Caddy nằm trong volume riêng và có thể xin lại, không nằm trong backup AWG.

Nếu lần cài đầu lỗi sau khi tạo database, giữ `.runtime/init.env` và chạy lại
`sudo bash install.sh` để tiếp tục. Không xóa volume để xử lý lỗi thông thường.
Script từ chối dùng database có sẵn không thuộc lần khởi tạo đang dở.

Sau lần cài thành công, chạy lại installer không áp lại INIT_* hay đổi subnet.
Để cập nhật website: `git pull --ff-only`, kiểm tra site, rồi
`sudo docker compose restart caddy`. Đổi file site tại chỗ không cần rebuild AWG.

Không tự cập nhật wg-easy bằng tag `latest`: backup trước, cập nhật đồng thời
WG_VERSION/WG_COMMIT, kiểm tra lại patch với source mới, chuẩn bị build directory
mới và test trên VPS thử nghiệm. Không thay CIDR/cổng sau khi đã tạo peer.

## Giới hạn kiểm chứng hiện tại

Đã áp patch lên source tag 15.5.0, kiểm tra cú pháp Bash/JavaScript, Docker Compose
và tài nguyên website cục bộ. Chưa chạy build Docker, DKMS, TLS, trình duyệt panel
hoặc tunnel trên VPS Linux thật từ môi trường Windows này. Installer kiểm tra
đăng nhập/API/cookie/asset panel bằng mật khẩu ban đầu, cùng CIDR/cổng, trước khi
bỏ INIT_* và mở web. Workflow GitHub Actions sẽ build image trên Linux khi push;
vẫn cần nghiệm thu tunnel bằng client thật trước khi dùng production.

## Nguồn upstream

- https://github.com/wg-easy/wg-easy/releases/tag/v15.5.0
- https://wg-easy.github.io/wg-easy/latest/advanced/config/unattended-setup/
- https://wg-easy.github.io/wg-easy/latest/advanced/config/amnezia/
- https://github.com/amnezia-vpn/amneziawg-linux-kernel-module
- https://github.com/caddyserver/caddy/releases/tag/v2.11.9

wg-easy giữ giấy phép AGPL-3.0 upstream. Source upstream và patch tương ứng nằm
trong `.build/wg-easy` và `scripts/patch-upstream.mjs`; giữ thông tin giấy phép và
cung cấp source tương ứng nếu phân phối image đã chỉnh sửa. Tài nguyên website
giữ quyền sử dụng của bản gốc.
