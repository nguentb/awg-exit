# WireGuard exit + website + Beszel

Bộ cài Ubuntu 24.04 chỉ dùng **WireGuard thường + wg-easy v14**, web và Beszel.
Tên repo và namespace Docker được giữ để không đổi URL GitHub hoặc volume hiện có.

| Dịch vụ | Địa chỉ / cổng |
|---|---|
| Website HTML | `https://DOMAIN/`, TCP/443 |
| Panel wg-easy v14 | `https://DOMAIN/wg/` |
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
không cần DKMS/PPA bổ sung. Docker Compose **2.24+** được yêu cầu. Bộ cài không
tự nâng phiên bản Docker đã tồn tại.

Sau khi lưu mật khẩu vào password manager, có thể xóa `.runtime/wg-credentials.txt`.
**Giữ `.runtime/wg.env` và `.runtime/wg-state.json`**. Không commit `.env`, runtime
hoặc backup. File `.env` là shell config đáng tin cậy do quản trị viên chỉnh.

## Cập nhật bộ cài WireGuard hiện có

```bash
cd ~/awg-exit
git pull --ff-only
sudo bash scripts/prepare.sh
sudo bash scripts/start-wg.sh
sudo bash scripts/monitor.sh
sudo bash scripts/verify.sh
```

Giữ nguyên `.env`, runtime và volume WireGuard/Beszel. Bộ cài không xử lý hoặc
chuyển đổi giao thức cũ. Chỉ có panel `/wg/` và monitor `/monitor/`.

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

## wg-easy có sẵn trong repo của bạn

- Source nguyên bản v14 và giấy phép: `vendor/`.
- Image Docker dựng sẵn amd64/arm64, checksum SHA256: GitHub Release
  https://github.com/nguentb/awg-exit/releases/tag/wg-easy-v14-bundle1 .
- `prepare.sh` tự tải archive từ Release của repo này, kiểm tra checksum rồi
  `docker load`. Không pull wg-easy từ GHCR upstream, không build trên VPS.
- Nếu đúng image đã có cục bộ, script không tải lại. Archive tải về được cache
  tại `.build/bundles/`. Compose đặt `pull_policy: never` cho dịch vụ wg.
- `WG_IMAGE` cũ trong `.env` không còn được dùng. Tên image và phiên bản bundle
  được cố định trong `scripts/bundle.env` và compose để tránh pull nhầm upstream.
- Caddy, Beszel, helper Node và package Ubuntu vẫn tải từ các nguồn của chúng.

Image được build một lần trên GitHub Actions từ source lưu trong repo (không
sửa ứng dụng/Dockerfile upstream), sau đó mới phát hành khi kiểm thử amd64 đạt.
Source và giấy phép upstream đi kèm mỗi release. Các job Linux kiểm tra cả
8443/10.6.6.0/24 và 9443/10.20.30.0/24, login, peer, QR và reverse proxy.
