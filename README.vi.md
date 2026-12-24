<p align="center"><img src="docs/images/logo.svg" width="96" alt=""></p>
<h1 align="center">KubeNice</h1>
<p align="center"><b>Cloud database của riêng mình, chạy trên server của mình.</b><br>PostgreSQL, MySQL, Redis và các ứng dụng dùng chúng, quản lý chung trên một trang web.</p>
<p align="center"><a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-2350c4" alt="Giấy phép: Apache-2.0"></a> <img src="https://img.shields.io/badge/status-alpha-f59e0b" alt="Trạng thái: alpha"></p>
<p align="center"><a href="README.md">English</a> · Tiếng Việt</p>
<p align="center"><a href="#cài-đặt">Cài đặt</a> · <a href="#làm-được-gì">Tính năng</a> · <a href="docs/vi/install.md">Tài liệu</a> · <a href="https://github.com/kubenice/kubenice/issues">Báo lỗi</a></p>

![Tạo một database PostgreSQL trên console KubeNice](docs/images/create-vi.png)

KubeNice dùng giống Amazon RDS, nhưng chạy trên server Linux của mình. Trả lời ba câu hỏi, vài phút sau có một PostgreSQL kèm replica dự phòng. Từ đó đặt lịch backup, mở cho bên ngoài kết nối, xem query nào đang làm nó bận. Ứng dụng deploy ngay bên cạnh, KubeNice tự nối vào database nên không ai phải copy mật khẩu.

Tất cả chạy trên Kubernetes. Phần đó trình cài đặt lo, chưa biết Kubernetes vẫn dùng được.

## Cài đặt

Trên một server Linux có systemd:

```sh
curl -fsSL https://raw.githubusercontent.com/kubenice/kubenice/main/install.sh | sudo sh
```

Server bọn mình dùng để test có 8 GB RAM, cài hết khoảng 3 phút. Cài xong, script in ra địa chỉ và mật khẩu:

```
KubeNice is ready.

  Open       http://192.0.2.10:30080
  User       admin
  Password   <generated for you>
```

Còn ba bước nữa là có database đầu tiên:

1. Đăng nhập, vào **Nền tảng → Cài đặt & cập nhật**, bấm **Khởi tạo KubeBlocks** rồi tích chọn engine cần dùng.
2. Tạo một project.
3. Bấm **Tạo database**.

Sau này muốn cập nhật thì chạy lại đúng lệnh trên, hoặc bấm nút cập nhật trong console.

### Đã có cluster sẵn

Trỏ script vào cluster đó. Script chỉ cài KubeNice bằng Helm, những thứ khác để nguyên:

```sh
curl -fsSL https://raw.githubusercontent.com/kubenice/kubenice/main/install.sh | KUBECONFIG=$HOME/.kube/config sh
```

Muốn xem trước script làm gì thì đọc [ở đây](https://github.com/kubenice/kubenice/blob/main/install.sh). Những cách cài khác nằm trong trang [Cài KubeNice](docs/vi/install.md): tự cài bằng Helm, gắn tên miền, thêm server, gỡ bỏ, hay mở lên xem thử bằng Docker.

## Làm được gì

![PostgreSQL, MySQL, Redis, MongoDB, MariaDB, Valkey, Kafka, NATS, Memcached, Typesense, MinIO và RustFS](docs/images/engines.png)

### Tạo database bằng cách điền form

Cả mười hai engine ở trên đều tạo được mà không phải viết YAML. Tăng cấu hình, chuyển sang replica, nới ổ đĩa, nâng version cũng bấm trên web, việc nào chưa gấp thì để dành đến khung giờ bảo trì hằng tuần. Ngoài ra còn cài được 34 engine nữa, như ClickHouse và Elasticsearch, cho ai quen viết manifest của KubeBlocks.

Backup chạy theo lịch, restore ra một database mới. PostgreSQL, MySQL, MariaDB, MongoDB và Redis còn [quay lại được một thời điểm](docs/vi/point-in-time.md), như giây ngay trước lúc lỡ tay xoá bảng.

### Biết vì sao database chậm

![Những query chậm nhất của một database PostgreSQL](docs/images/database-vi.png)

Database nào cũng có sẵn biểu đồ và log. Với PostgreSQL, MySQL và MariaDB, console còn cho thấy ai đang kết nối, session nào đang chặn session khác, query nào tốn thời gian. Thấy query có vấn đề thì hủy luôn tại chỗ. Cảnh báo gửi qua Telegram hoặc webhook.

### Chạy ứng dụng ngay bên cạnh

![Danh mục mẫu ứng dụng](docs/images/templates-vi.png)

Có 33 mẫu dựng sẵn như WordPress, n8n, Grafana, Vaultwarden. Ứng dụng nào cần database thì tạo luôn trong cùng form. Image, Helm chart, file Compose hay YAML của mình cũng đưa lên được.

Nối với Git repo thì push lên branch là lên bản mới. Bản mới chạy không ổn thì bản cũ tự quay lại.

### Hỏng một server vẫn còn dữ liệu

Thêm server ngay trên console, mỗi volume sẽ có thêm một bản trên server thứ hai. Server chết thì ứng dụng tự chạy lại ở chỗ khác, còn database chỉ có một instance thì console chỉ từng bước để đưa nó lên lại.

### Dùng chung cho cả nhóm

Ai xem được gì, sửa được gì là theo project và vai trò, mọi thay đổi đều ghi vào audit log. Console có tiếng Việt và tiếng Anh. Nó không tải font, script hay công cụ thống kê từ trang nào khác, nên mạng nội bộ không ra internet vẫn mở được.

## Nên biết trước

- KubeNice đang là bản alpha, từ bản này sang bản khác vẫn có thể thay đổi.
- Database không phụ thuộc vào KubeNice. Chúng là resource [KubeBlocks](https://github.com/apecloud/kubeblocks) nằm trong cluster của mình, gỡ KubeNice đi vẫn chạy.
- Mỗi KubeNice quản lý một cluster, dùng với KubeBlocks 1.0.x. Bản này KubeNice tự cài.
- Source code sẽ công khai ở chính repo này khi đủ gọn gàng để người khác cùng làm. Trước mắt ở đây có trình cài đặt, tài liệu và chỗ báo lỗi.

## Tài liệu

- [Cài KubeNice](docs/vi/install.md): các cách cài khác, thêm server, cập nhật, gỡ bỏ
- [Deploy ứng dụng từ Git](docs/vi/deploy-from-git.md)
- [Hoạt động, user và database bên trong PostgreSQL, MySQL và MariaDB](docs/vi/database-users.md)
- [Terminal trong ứng dụng và database](docs/vi/terminal.md)
- [Quay lại một thời điểm](docs/vi/point-in-time.md)
- [Khi một server chết](docs/vi/node-failure.md)
- [Backup dữ liệu của chính KubeNice](docs/vi/backup-restore.md)
- [Toàn bộ cài đặt](docs/vi/configuration.md)

## Hỏi đáp và báo lỗi

Mở một [issue](https://github.com/kubenice/kubenice/issues). Riêng lỗi bảo mật thì làm theo [SECURITY.md](SECURITY.md), đừng mở issue công khai.

KubeNice dùng giấy phép [Apache-2.0](LICENSE).
