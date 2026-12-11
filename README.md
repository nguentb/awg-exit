# WireGuard exit + website + Beszel

## Cài nhanh trên VPS mới

Trên **Ubuntu 24.04**, chạy một dòng:

```bash
curl -fsSL https://raw.githubusercontent.com/nguentb/awg-exit/main/setup.sh | sudo bash && sudo wg-manager
```

Chương trình tự cài vào **`/opt/wg-manager`** rồi mở menu. Chọn **1** để cài
wg-easy + web/SSL, hoặc **2** để chọn chế độ cài Beszel. Nhấn Enter để giữ giá trị
mặc định trong các câu hỏi cấu hình.

Trước khi cài web/SSL, trỏ domain về VPS và mở TCP/80, TCP/443; với WireGuard,
mở thêm UDP/8443 hoặc cổng WG_PORT bạn chọn. Giữ nguyên cổng SSH.

Mở lại menu: `sudo wg-manager`. Cập nhật script: `sudo wg-manager update`.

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

### Cài chương trình menu

```bash
sudo apt-get update
sudo apt-get install -y git
sudo git clone https://github.com/nguentb/awg-exit.git /opt/wg-manager
sudo bash /opt/wg-manager/setup.sh
sudo wg-manager
```

Menu:

```text
1) Cai dat wg-easy + website + SSL
2) Cai dat Beszel
3) Cap nhat script
0) Thoat
```

Chương trình hỏi từng giá trị cấu hình, gợi ý giá trị hiện có/mặc định trong
ngoặc; Enter để giữ. Giá trị sai định dạng được hỏi lại. Domain và email mẫu
phải thay bằng thông tin thật; domain cần trỏ DNS về VPS để xin SSL.
Hash bcrypt được nhập ẩn; Enter giữ hash có sẵn. Không tự sinh mật khẩu panel.

Lựa chọn 1 hỏi domain, email SSL, WG_HOST, WG_PORT, WG_DEFAULT_ADDRESS,
WG_DEFAULT_DNS, PORT, LANG, PASSWORD_HASH rồi chỉ cài WireGuard + web/Caddy.
Lựa chọn 2 mở menu con:

```text
1) Chi Hub
2) Hub + Agent (Docker cung VPS)
3) Chi Agent (binary/systemd)
0) Quay lai
```

Chỉ Hub và Hub+Agent hỏi domain, email SSL, email Beszel; tự cài Docker nếu thiếu
và chạy Caddy, không cần cài WireGuard trước. Nếu chưa cài Beszel, `/monitor/`
chưa hoạt động; tương tự `/wg/` khi chưa cài WireGuard. Website/SSL dùng chung.

`.env` được ghi quyền 600, bản trước lưu trong `.runtime/env-backups/`. Phiên bản
image giữ mặc định của bộ cài, không hỏi trong menu. Nếu Beszel đã được tạo,
chạy lại không đặt lại email/mật khẩu tài khoản hiện có.

Từ nay cài trên VPS mới tại **`/opt/wg-manager`**, lệnh chương trình là
**`sudo wg-manager`**. `setup.sh` cài launcher vào `/usr/local/bin/wg-manager`;
nếu chạy setup từ một thư mục tải về khác, nó sẽ clone repo vào vị trí chuẩn.
Không di chuyển/xóa `/opt/wg-manager` sau khi cài.

Cập nhật script từ bất kỳ thư mục nào:

```bash
sudo wg-manager update
```

Hoặc chọn **3** trong menu. Update chỉ lấy code mới bằng Git fast-forward, không
ghi lại `.env`, không tải lại image hay restart VPN/web/Beszel. Nếu code có sửa
tay hoặc một lần cài khác đang chạy, chương trình dừng để giữ nguyên dữ liệu.
Sau update, mở lại `sudo wg-manager`; chọn 1/2 khi cần áp dụng thay đổi dịch vụ.
Chọn 0 chỉ thoát menu, dịch vụ tiếp tục chạy.

### Cài trực tiếp, không qua menu

DNS A của DOMAIN trỏ thẳng về public IPv4 VPS. Cloudflare chọn DNS only. Mở
TCP/80, TCP/443, UDP/8443 (hoặc WG_PORT bạn chọn), giữ cổng SSH hiện có.

```bash
sudo apt-get update
sudo apt-get install -y git
sudo git clone https://github.com/nguentb/awg-exit.git /opt/wg-manager
cd /opt/wg-manager
sudo cp .env.example .env
sudo nano .env
sudo bash install.sh
sudo bash scripts/verify.sh
```

Ví dụ `.env`:

```dotenv
DOMAIN=vpn.tenmien.com
WG_HOST=83.141.95.87
ACME_EMAIL=admin@tenmien.com
LANG=en
PASSWORD_HASH='$2a$12$s29helMHxnEwK0Y9FU.Q2eMOFa3bt6ATZJz5gOhfhMHY99LCGBWfq'
PORT=51821
WG_PORT=8443
WG_DEFAULT_ADDRESS=10.0.8.x
WG_DEFAULT_DNS=9.9.9.9
CADDY_IMAGE=caddy:2.11.9-alpine
BESZEL_VERSION=0.21.2
```

Các biến được truyền trực tiếp vào container giống `docker run`, gồm LANG,
PASSWORD_HASH, PORT, WG_HOST, WG_DEFAULT_ADDRESS và DNS.
Hash mặc định chính là hash bạn cung cấp, không được tự sinh hay thay thế.
**Giữ dấu nháy đơn quanh hash** để ký tự `$` không bị shell/Compose nội suy.
Đăng nhập bằng mật khẩu gốc tương ứng với hash, không dán hash vào ô mật khẩu.

**`WG_PORT` trong `.env` là cổng public và cổng ghi trong file client.** Chỉ sửa
biến này, ví dụ `WG_PORT=8443` thì client có `Endpoint = 83.141.95.87:8443`.
Bộ cài dùng cùng cổng ở VPS, container và file client: mặc định `8443:8443/udp`.
Bên trong container, WG_PORT và WG_CONFIG_PORT đều lấy WG_PORT từ `.env`.
Không cần đặt WG_CONFIG_PORT riêng trong `.env`.
`PORT=51821` là cổng panel nội bộ; Caddy theo giá trị này tại `/wg/`, không publish
trực tiếp 51821 ra Internet. NET_ADMIN, SYS_MODULE và hai sysctl giống lệnh mẫu.
Dữ liệu vẫn dùng volume hiện có; không tự động nhập thư mục `~/.wg-easy` bên ngoài.

`WG_DEFAULT_ADDRESS=10.0.8.x` tương ứng `10.0.8.0/24`, server `.1`, peer từ `.2`.
v14 cố định `/24`; subnet cần chọn trước lần cài đầu. Thay subnet khi đã có peer
bị chặn để tránh cấu hình JSON cũ không khớp. Port, DNS và hash có thể sửa trong
`.env` rồi chạy lại `start-wg.sh`; xuất lại config client nếu đổi endpoint/DNS.

Panel dùng **mật khẩu**, không có username/2FA như v15. Không có bước build Node,
không cần DKMS/PPA bổ sung. Docker Compose **2.24+** được yêu cầu. Bộ cài không
tự nâng phiên bản Docker đã tồn tại.

**Giữ `.env` và `.runtime/wg-state.json`**. Không commit `.env`, runtime
hoặc backup. File `.env` là shell config đáng tin cậy do quản trị viên chỉnh.

## Cập nhật bộ cài WireGuard hiện có

```bash
cd /opt/wg-manager
sudo wg-manager update
sudo bash scripts/prepare.sh
sudo bash scripts/start-wg.sh
sudo bash scripts/monitor.sh
sudo bash scripts/verify.sh
```

Nếu dùng bản cấu hình cũ, bổ sung các biến ở ví dụ trên vào `.env`. Giữ
WG_DEFAULT_ADDRESS khớp subnet đang dùng (ví dụ `10.6.6.x`), không đổi subnet
có peer chỉ để khớp mặc định mới. WG_SUBNET, WG_DNS, VPN_HOST và `.runtime/wg.env`
cũ không còn được đọc. WG_CONFIG_PORT cũ trong `.env` cũng bị bỏ qua: đặt đúng
WG_PORT bằng cổng public bạn muốn. Sao lưu cấu hình cũ nếu cần.
Giữ runtime và volume WireGuard/Beszel. Bộ cài không xử lý hoặc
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

### Ba chế độ cài

- **Chỉ Hub**: giao diện/database ở `/monitor/`, không tạo system local và không
  khởi động agent mới. Không tự gỡ agent đã có từ trước.
- **Hub + Agent**: hai container cùng VPS, ghép local system tự động qua Unix socket.
- **Chỉ Agent**: cài binary native bằng installer Beszel chính thức đã lưu trong
  `vendor/beszel`, chạy service `beszel-agent` của systemd; không cài Hub/Caddy/Docker.

Agent binary hỏi **Hub URL, public key ssh-ed25519, cổng agent (45876), token** từ
Add System của panel Beszel. Dán từng trường, không dán cả lệnh shell. Cấu hình
lưu quyền 600 tại `.runtime/binary-agent/config.json`; binary/service do installer
upstream quản lý ở `/opt/beszel-agent` và systemd. Binary được tải đúng phiên bản
BESZEL_VERSION từ release upstream, có kiểm tra checksum. Auto-update được tắt.

Kết nối ra Hub dùng HUB_URL/token qua WebSocket; xem trạng thái online trong Hub.
Nếu dùng cách Hub chủ động kết nối SSH đến agent, cần mở đúng cổng agent ở
firewall. Không cài thêm agent binary nếu Docker local agent đang chạy.

Chuyển Hub-only sang Hub+Agent dùng lại tài khoản đã tạo, không reset mật khẩu.
Cần file credentials ban đầu còn đúng; nếu bạn đã đổi mật khẩu/xóa credentials,
hãy dùng Agent-only với key/token từ panel thay vì đặt lại database Hub.

Không có tính năng nhận/chạy lệnh từ web trong bản này.

Hub/agent cùng server, hub chỉ trong Docker backend, agent dùng Unix socket và
host networking. Không mở TCP/8090 hoặc TCP/45876. Tài khoản độc lập, email mặc
định ACME_EMAIL, mật khẩu ngẫu nhiên:

```bash
sudo cat .runtime/monitor/credentials.txt
```

Lựa chọn 2 tự ghép agent và đợi online. Cập nhật riêng monitoring khi Docker đã có:

```bash
sudo wg-manager update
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
`.runtime/wg-state.json` và `.env` riêng, bảo mật chúng.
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
8443→8443/10.0.8.0/24 và 9443→9443/10.20.30.0/24, login, peer, DNS,
QR, cổng panel tùy chỉnh và reverse proxy.
