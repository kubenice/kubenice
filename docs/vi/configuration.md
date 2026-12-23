# Toàn bộ cài đặt

[English](../configuration.md) · Tiếng Việt

KubeNice đọc cài đặt từ flag dòng lệnh và biến môi trường. Flag thắng biến môi trường, biến môi trường thắng giá trị mặc định. Tên biến môi trường là `KUBENICE_` cộng tên flag viết hoa, dấu gạch ngang đổi thành gạch dưới, nên `--listen-address` thành `KUBENICE_LISTEN_ADDRESS`. Biến môi trường để trống coi như chưa đặt.

Lúc khởi động, server kiểm tra mọi giá trị. Có giá trị sai thì nó in flag, biến môi trường và lý do ra stderr rồi thoát với mã 2.

`kubenice --version` in ra version rồi thoát.

## Các cài đặt

| Flag | Biến môi trường | Mặc định | Ý nghĩa |
| --- | --- | --- | --- |
| `--listen-address` | `KUBENICE_LISTEN_ADDRESS` | `:8080` | Địa chỉ server lắng nghe. |
| `--data-dir` | `KUBENICE_DATA_DIR` | `./data` | Thư mục chứa database SQLite. Container image đặt là `/data`. |
| `--kubeconfig` | `KUBENICE_KUBECONFIG` | trống | Đường dẫn tới file kubeconfig. Để trống thì dùng biến môi trường `KUBECONFIG`. |
| `--kube-context` | `KUBENICE_KUBE_CONTEXT` | trống | Context dùng trong kubeconfig. Phải có đường dẫn kubeconfig. |
| `--project-cluster-role` | `KUBENICE_PROJECT_CLUSTER_ROLE` | trống | ClusterRole mà KubeNice gắn vào namespace của từng project để đọc được Secret ở đó. Helm chart đặt sẵn. Để trống, hoặc khi có đường dẫn kubeconfig, thì KubeNice không tạo RoleBinding. |
| `--kubeblocks-namespace` | `KUBENICE_KUBEBLOCKS_NAMESPACE` | `kb-system` | Namespace chạy KubeBlocks, cũng là chỗ cất credential của backup repository. |
| `--tls-cert-file` | `KUBENICE_TLS_CERT_FILE` | trống | File chứng chỉ TLS. Đặt cùng `--tls-key-file`. |
| `--tls-key-file` | `KUBENICE_TLS_KEY_FILE` | trống | File private key TLS. Đặt cùng `--tls-cert-file`. |
| `--log-level` | `KUBENICE_LOG_LEVEL` | `info` | `debug`, `info`, `warn` hoặc `error`. |
| `--log-format` | `KUBENICE_LOG_FORMAT` | `json` | `json` hoặc `text`. |
| `--cookie-secure` | `KUBENICE_COOKIE_SECURE` | `auto` | Cookie phiên đăng nhập có thuộc tính Secure hay không: `auto`, `true` hoặc `false`. |
| `--trusted-proxies` | `KUBENICE_TRUSTED_PROXIES` | trống | CIDR của các reverse proxy tin cậy, cách nhau bằng dấu phẩy, ví dụ `10.0.0.0/8`. |
| `--session-idle-timeout` | `KUBENICE_SESSION_IDLE_TIMEOUT` | `2h` | Không thao tác gì trong chừng này thì phiên đăng nhập kết thúc. |
| `--session-max-lifetime` | `KUBENICE_SESSION_MAX_LIFETIME` | `12h` | Một phiên đăng nhập kéo dài tối đa bao lâu. |
| `--audit-retention-days` | `KUBENICE_AUDIT_RETENTION_DAYS` | `90` | Giữ audit log bao nhiêu ngày. `0` là giữ mãi. |
| `--shutdown-timeout` | `KUBENICE_SHUTDOWN_TIMEOUT` | `15s` | Khi server dừng, các request đang chạy được thêm bao lâu để xong. |
| `--admin-password` | `KUBENICE_ADMIN_PASSWORD` | trống | Mật khẩu ban đầu của tài khoản `admin`. |
| `--secret-key` | `KUBENICE_SECRET_KEY` | trống | Key AES-256 dài 32 byte (64 ký tự hex hoặc base64) để mã hóa SSH key, kubeconfig và join token đã lưu. Để trống thì KubeNice tự sinh và đọc `<data-dir>/master.key` (`0600`). |
| `--terminal` | `KUBENICE_TERMINAL` | `false` | `true` hoặc `false`. Bật lên thì những người được admin cho phép mở được shell trong container của app và database. Cài bằng Helm chart thì đặt `terminal.enabled=true`, chart sẽ cấp luôn quyền `pods/exec` trong namespace của các project. |
| `--metrics-url` | `KUBENICE_METRICS_URL` | trống | URL của query API tương thích Prometheus. Để trống thì KubeNice dùng kho metrics cài bằng nút **Bật giám sát** trên console, nếu có. |
| `--metrics-bearer-token-file` | `KUBENICE_METRICS_BEARER_TOKEN_FILE` | trống | File chứa bearer token của nguồn metrics. |
| `--metrics-ca-file` | `KUBENICE_METRICS_CA_FILE` | trống | CA bundle đã ký chứng chỉ TLS của nguồn metrics. |
| `--logs-url` | `KUBENICE_LOGS_URL` | trống | URL query API của VictoriaLogs. Để trống nghĩa là không có kho log cũ. |
| `--logs-bearer-token-file` | `KUBENICE_LOGS_BEARER_TOKEN_FILE` | trống | File chứa bearer token của kho log. |
| `--logs-ca-file` | `KUBENICE_LOGS_CA_FILE` | trống | CA bundle đã ký chứng chỉ TLS của kho log. |
| `--metrics-listen-address` | `KUBENICE_METRICS_LISTEN_ADDRESS` | `:9090` | Địa chỉ phục vụ `/metrics` của chính KubeNice. `--metrics-listen-address=""` thì tắt. |
| `--alert-evaluation-interval` | `KUBENICE_ALERT_EVALUATION_INTERVAL` | `1m` | Bao lâu tính lại quy tắc cảnh báo một lần, ít nhất `15s`. |
| `--alert-repeat-interval` | `KUBENICE_ALERT_REPEAT_INTERVAL` | `4h` | Cảnh báo còn đó mà chưa ai xác nhận thì bao lâu báo lại một lần, ít nhất `15m`. |
| `--alert-retention-days` | `KUBENICE_ALERT_RETENTION_DAYS` | `90` | Giữ cảnh báo đã xong và lịch sử gửi bao nhiêu ngày. `0` là giữ mãi. |
| `--notification-secret` | `KUBENICE_NOTIFICATION_SECRET` | trống | `<namespace>/<name>` của Kubernetes Secret chứa secret các kênh thông báo. |
| `--external-url` | `KUBENICE_EXTERNAL_URL` | trống | URL công khai của console, dùng cho link trong thông báo. |
| `--maintenance-default-window` | `KUBENICE_MAINTENANCE_DEFAULT_WINDOW` | trống | Khung giờ bảo trì hằng tuần theo UTC cho database chưa đặt riêng, viết theo dạng `ddd:hh:mm-ddd:hh:mm`, ví dụ `Sun:18:00-Sun:19:00`. Để trống là không có. |
| `--exposure-port-range` | `KUBENICE_EXPOSURE_PORT_RANGE` | `30000-32767` | Khoảng port ngoài (`first-last`) cấp cho database được mở ra ngoài. Phải nằm trong `--service-node-port-range` của Kubernetes API server. |
| `--update-check` | `KUBENICE_UPDATE_CHECK` | `true` | `true` hoặc `false`. KubeNice có tìm bản mới hay không. |
| `--update-chart` | `KUBENICE_UPDATE_CHART` | `oci://ghcr.io/kubenice/charts/kubenice` | Địa chỉ OCI của Helm chart KubeNice. Phải bắt đầu bằng `oci://`. |
| `--update-image` | `KUBENICE_UPDATE_IMAGE` | `ghcr.io/kubenice/kubenice` | Repository chứa container image, mỗi tag là một bản phát hành KubeNice. |

Thời lượng viết theo cú pháp Go, như `30m` hoặc `2h`, và phải lớn hơn 0. Thời gian chờ khi không thao tác không được dài hơn thời gian tối đa của phiên.

## Ghi chú

### Truy cập Kubernetes

Có đường dẫn kubeconfig (từ flag, `KUBENICE_KUBECONFIG` hoặc `KUBECONFIG`) thì server dùng file đó với context ở `--kube-context`, không đặt thì dùng context hiện tại của file. Không có đường dẫn thì server dùng service account khi chạy trong pod, hoặc cluster đang quản lý được lưu trong SQLite. Không có cái nào thì server chạy ở chế độ chưa cấu hình, để quản trị viên đăng nhập rồi tạo cluster `k3s` qua SSH hoặc kết nối một `kubeconfig` ở Nền tảng > Node. Đặt `--kube-context` mà không có đường dẫn kubeconfig thì báo lỗi.

Khi chạy trong cluster, KubeNice không có quyền đọc Secret trên cả cluster. Nếu đặt `--project-cluster-role`, nó tạo RoleBinding `kubenice-project` tới ClusterRole đó trong namespace của project lúc tạo hoặc nhận project, xóa khi xóa project, và lúc khởi động thì tạo lại những cái bị thiếu. Có đường dẫn kubeconfig thì nó dùng quyền của user trong kubeconfig và bỏ qua RoleBinding. User đó cần quyền `create` trên `pods/portforward` trong namespace của các project để KubeNice xem được session và quản lý user bên trong database, và quyền `create` trên `pods/exec` nếu dùng [terminal](terminal.md).

### Mật khẩu admin

Tài khoản `admin` được tạo ở lần chạy đầu, chỉ khi database chưa có tài khoản nào. Sau đó cài đặt này không còn tác dụng. Để trống thì server sinh mật khẩu, ghi một lần vào log ở mức WARN và bắt đổi ở lần đăng nhập đầu. Mật khẩu tự đặt phải đạt yêu cầu về độ mạnh, không thì server thoát.

Lúc khởi động server có ghi cấu hình ra log, mật khẩu trong đó được che đi.

### TLS và cookie

Không có `--tls-cert-file` và `--tls-key-file` thì server chạy HTTP thường. Đặt cả hai để chạy HTTPS. Với `--cookie-secure=auto`, thuộc tính Secure của cookie tùy theo request đến bằng đường nào. Đặt `false` khi mở console qua HTTP thường, như file Compose mẫu, hoặc `true` khi TLS kết thúc ở proxy phía trước.

### Proxy tin cậy

Chạy sau reverse proxy thì ghi dải địa chỉ của proxy vào `--trusted-proxies`, để server phân biệt được proxy với client kết nối thẳng.

### Cập nhật trực tiếp qua proxy

Console giữ một request mở lâu tới `GET /api/v1/changes`, là luồng server-sent events báo database nào vừa thay đổi. Proxy đứng trước KubeNice phải cho luồng này đi qua mà không buffer, và để nó im lặng được ít nhất 25 giây, bằng nhịp heartbeat của server. Server gửi `X-Accel-Buffering: no`, nginx hiểu header này. Dùng ingress-nginx thì đặt thêm được annotation `nginx.ingress.kubernetes.io/proxy-buffering: "off"`. Luồng không kết nối được thì console chuyển sang hỏi định kỳ, và thanh trên cùng báo cập nhật trực tiếp đang tạm dừng.

### Log và audit

Log ứng dụng ra stderr theo định dạng đã chọn. Audit log luôn ra stdout dạng JSON từng dòng, bất kể `--log-format`, đồng thời lưu trong database cho tới khi hết hạn giữ.

### Endpoint kiểm tra sức khỏe

`GET /healthz` trả 200 khi tiến trình đang chạy. `GET /readyz` trả 503 khi kho dữ liệu chưa sẵn sàng. Từ lúc khởi động tới lần sẵn sàng đầu tiên, nó cũng trả 503 khi Kubernetes API của cluster đã cấu hình hoặc cache KubeBlocks chưa sẵn sàng. Sau đó cluster có lỗi thì chỉ ghi trong nội dung trả về, để console vẫn mở được. Khi chưa cấu hình cluster nào, `kubernetes` được báo là `unconfigured` mà `/readyz` không lỗi. Thiếu KubeBlocks cũng được ghi trong nội dung trả về và không làm nó lỗi.

## Helm chart

Chart đặt các biến môi trường này từ values:

| Value | Đặt |
| --- | --- |
| `kubeblocks.namespace` | `KUBENICE_KUBEBLOCKS_NAMESPACE` |
| `config.logLevel` | `KUBENICE_LOG_LEVEL` |
| `config.logFormat` | `KUBENICE_LOG_FORMAT` |
| `config.cookieSecure` | `KUBENICE_COOKIE_SECURE`. Với `auto`, chart đặt `true` khi ingress đang bật và có `tls`, vì pod phía sau chỉ thấy HTTP thường |
| `config.trustedProxies` | `KUBENICE_TRUSTED_PROXIES` |
| `config.exposurePortRange` | `KUBENICE_EXPOSURE_PORT_RANGE` |
| `config.metricsUrl`, `metrics.bundled.enabled` | `KUBENICE_METRICS_URL`. Khi `config.metricsUrl` trống và `metrics.bundled.enabled` là `true`, chart trỏ tới service VictoriaMetrics đi kèm |
| `config.logsUrl`, `logs.bundled.enabled` | `KUBENICE_LOGS_URL`. Khi `config.logsUrl` trống và `logs.bundled.enabled` là `true`, chart trỏ tới service VictoriaLogs đi kèm |
| `config.externalUrl`, `ingress.hosts` | `KUBENICE_EXTERNAL_URL`. Khi `config.externalUrl` trống và ingress đang bật, chart dùng host đầu tiên của ingress |
| `config.alertEvaluationInterval` | `KUBENICE_ALERT_EVALUATION_INTERVAL` |
| `config.alertRepeatInterval` | `KUBENICE_ALERT_REPEAT_INTERVAL` |
| `config.alertRetentionDays` | `KUBENICE_ALERT_RETENTION_DAYS` |
| `admin.password`, `admin.existingSecret` | `KUBENICE_ADMIN_PASSWORD`, đọc từ một Secret |

Chart cũng đặt `KUBENICE_DATA_DIR`, `KUBENICE_LISTEN_ADDRESS`, `KUBENICE_PROJECT_CLUSTER_ROLE` và `KUBENICE_NOTIFICATION_SECRET`. Cài đặt nào khác thì thêm vào `extraEnv`:

```yaml
extraEnv:
  - name: KUBENICE_AUDIT_RETENTION_DAYS
    value: "30"
```

## Docker Compose

File mẫu `deploy/compose/compose.yaml` đặt `KUBENICE_KUBECONFIG`, `KUBENICE_DATA_DIR`, `KUBENICE_ADMIN_PASSWORD` và `KUBENICE_COOKIE_SECURE`. Biến nào khác thì thêm dưới `environment`.
