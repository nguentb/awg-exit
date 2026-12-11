# WireGuard exit + website + Beszel

Bộ cài Ubuntu 24.04: **WireGuard thường**, **wg-easy v14 nguyên bản**, không
cài/build AmneziaWG. Tên repository/project Docker `awg-exit` được giữ để cập
nhật tại chỗ và giữ nguyên dữ liệu website, SSL, Beszel.

| Dịch vụ | Địa chỉ / cổng |
|---|---|
| Website HTML | `https://DOMAIN/`, TCP/443 |
| Panel wg-easy v14 | `https://DOMAIN/wg/` |
| Đường dẫn cũ `/awg/` | Redirect về `/wg/` |
| WireGuard | UDP/8443 mặc định, đổi trong `.env` |
| Beszel hub + local agent | `https://DOMAIN/monitor/` |
| Caddy ACME | TCP/80; SSL cấp/gia hạn tự động |

## Cài mới

DNS A của DOMAIN trỏ thẳng về public IPv4 VPS. Cloudflare chọn DNS only. Mở
TCP/80, TCP/443, UDP/8443 (hoặc WG_PORT bạn chọn), giữ cổng SSH hiện có.

```bash
sudo apt-get update
sudo apt-get install -y git
git clone https://github.com/nguentb/awg-exit.git
cd awg-exit
cp .env.example .env
nano .env
sudo bash install.sh
sudo cat .runtime/wg-credentials.txt
sudo bash scripts/verify.sh
```

Ví dụ `.env`:

```dotenv
DOMAIN=vpn.tenmien.com
VPN_HOST=vpn.tenmien.com
ACME_EMAIL=admin@tenmien.com
WG_PORT=8443
WG_SUBNET=10.6.6.0/24
WG_DNS=1.1.1.1,1.0.0.1
WG_IMAGE=ghcr.io/wg-easy/wg-easy:14
CADDY_IMAGE=caddy:2.11.9-alpine
BESZEL_VERSION=0.21.2
```

**Port/subnet phải chọn trước lần cài đầu**. v14 nguyên bản ghi cố định prefix
`/24`, nên bộ cài nhận subnet IPv4 private `/24`, ví dụ `10.6.6.0/24` hoặc
`10.20.30.0/24`; không nhận `/16`, `/23`... Server là địa chỉ `.1`, peer từ `.2`.
Script kiểm tra trùng route host và mạng Docker `172.30.66.0/24`. Sau khởi tạo,
script từ chối thay port/subnet không khớp trạng thái đã lưu, tránh làm hỏng peer.

Panel dùng **mật khẩu**, không có username/2FA như v15. Mật khẩu ngẫu nhiên được
tạo tại VPS, bcrypt hash lưu trong `.runtime/wg.env`. Không có bước build Node,
không cần DKMS/PPA Amnezia. Docker Compose **2.24+** được yêu cầu. Bộ cài không
tự nâng phiên bản Docker đã tồn tại.

Sau khi lưu mật khẩu vào password manager, có thể xóa `.runtime/wg-credentials.txt`.
**Giữ `.runtime/wg.env` và `.runtime/wg-state.json`**. Không commit `.env`, runtime
hoặc backup. File `.env` là shell config đáng tin cậy do quản trị viên chỉnh.

## Chuyển VPS cũ từ AWG sang WireGuard thường

Mở UDP/8443 ở cloud firewall trước. Với UFW đang bật: `sudo ufw allow 8443/udp`.

```bash
cd ~/awg-exit # thay bằng thư mục clone thực tế
git pull --ff-only
nano .env
# Thêm WG_PORT=8443 và WG_SUBNET=10.6.6.0/24; bỏ WG_VERSION/WG_COMMIT cũ nếu muốn.
sudo bash install.sh
sudo cat .runtime/wg-credentials.txt
sudo bash scripts/verify.sh
```

Installer chạy WG mới ở container/IP/volume riêng, kiểm tra port, subnet, đăng
nhập và API trước. Sau đó dừng AWG cũ, backup `/etc/wireguard` vào
`backups/legacy-awg-*`, xóa container AWG và bỏ file autoload riêng của bộ cài cũ.
Không xóa volume AWG cũ, không purge package/PPA dùng chung với dịch vụ khác.
Nếu backup lỗi, AWG cũ được bật lại. Caddy restart ngắn để đổi upstream panel.
Đóng UDP/443 ở cloud firewall sau khi đã chuyển xong; web TCP/443 vẫn giữ.

**Peer AWG v15 không được chuyển tự động sang v14.** Tạo peer mới tại `/wg/`,
tải config/QR và import bằng client WireGuard thường. Kiểm tra handshake, IP
đầu ra và DNS. Bản này phục vụ IPv4 exit; config giữ `::/0` để tránh đi thẳng,
nhưng cần kiểm tra chặn IPv6/kill switch trên từng client.

## Website và SSL

Website trong `site/` là bản đầy đủ từ `D:\fake site\html`. Giữ web TCP/443 và
tắt HTTP/3. Caddy tự xin/gia hạn chứng chỉ khi DNS, TCP/80 và TCP/443 thông.
Không cần Certbot. `/wg/` dùng URL tương đối của v14 và Caddy strip prefix;
**không patch mã nguồn wg-easy**. v14 là phiên bản cũ được chọn theo yêu cầu.
Một số build v14 trả HTTP 500 thay vì 401 cho API peer chưa đăng nhập do lỗi
middleware upstream. Kiểm thử kiểm tra yêu cầu bị từ chối và không lộ danh sách
peer, đồng thời kiểm tra login/API sau xác thực. Bộ cài giữ image nguyên bản.

## Beszel

Hub/agent cùng server, hub chỉ trong Docker backend, agent dùng Unix socket và
host networking. Không mở TCP/8090 hoặc TCP/45876. Tài khoản độc lập, email mặc
định ACME_EMAIL, mật khẩu ngẫu nhiên:

```bash
sudo cat .runtime/monitor/credentials.txt
```

Installer tự ghép agent và đợi online. Cập nhật riêng monitoring:

```bash
git pull --ff-only
sudo bash scripts/monitor.sh
```

Agent đọc Docker socket; chỉ cấp tài khoản giám sát cho người quản trị tin cậy.
Không xóa `.runtime/monitor` (key/token/trạng thái). Giữ nguyên dữ liệu Beszel
khi chuyển VPN. Không dùng `docker compose down -v`.

## Kiểm tra, backup, cập nhật

```bash
sudo bash scripts/status.sh
sudo bash scripts/verify.sh
sudo docker compose logs --tail 100 wg caddy
sudo bash scripts/backup.sh
```

Backup WG tạm dừng VPN, giữ database JSON và khóa riêng. Sao lưu thêm
`.runtime/wg.env`, `.runtime/wg-state.json` và `.env` riêng, bảo mật chúng.
Beszel dùng `awg-exit_beszel_data`, `awg-exit_beszel_agent_data` và runtime riêng;
backup WG không bao gồm Beszel. Chứng chỉ Caddy giữ trong volume hiện có.

Cập nhật WG v14 image (giữ cấu hình port/subnet):

```bash
sudo bash scripts/backup.sh
sudo bash scripts/prepare.sh
sudo bash scripts/start-wg.sh
```

Lưu ý tag `:14` có thể thay đổi; muốn tái lập chính xác hãy đặt WG_IMAGE bằng
digest đã thử nghiệm. GitHub Actions kiểm tra module/kernel, login/API, tạo
peer và config, subpath Caddy, cùng hub/agent Beszel trên Linux. Tunnel Internet
thực tế vẫn cần nghiệm thu bằng client ở mạng ngoài.
