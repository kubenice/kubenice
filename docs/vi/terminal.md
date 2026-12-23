# Terminal trong ứng dụng và database

[English](../terminal.md) · Tiếng Việt

KubeNice mở được shell trong container đang chạy, ngay trên console. Cài xong thì terminal đang tắt, cập nhật cũng không tự bật lên. Bật lên rồi thì chỉ admin và những người được cấp quyền mới mở được.

Container làm được gì thì shell làm được nấy: đọc biến môi trường, Secret được mount, file. Với container của database thì đó là toàn bộ dữ liệu và mật khẩu, nên chỉ cấp cho ít người.

## Bật terminal

Admin vào **Nền tảng → Cài đặt & cập nhật → Terminal → Quản lý terminal** rồi bấm **Bật terminal**. Lúc terminal đang tắt mà admin bấm **Mở terminal** thì cũng thấy nút này. KubeNice tự sửa Helm release của mình rồi khởi động lại, nên console gián đoạn khoảng một phút, còn database và ứng dụng vẫn chạy. Nút **Tắt terminal** nằm cùng chỗ, bấm thì các terminal đang mở bị đóng luôn.

Bật lên là cho KubeNice thêm quyền chạy lệnh trong Pod (`create` trên `pods/exec`), chỉ trong namespace của các project. Người bấm phải có quyền `platform:manage`, trong các vai trò có sẵn thì chỉ Admin có. Audit log ghi lại mỗi lần bật tắt là `platform.terminals.set`.

Nút này dùng chung ServiceAccount với nút cập nhật. Đã đặt [`selfUpdate.enabled=false`](install.md#cập-nhật) thì console hiện lệnh để tự chạy. Thay `<version>` bằng phiên bản đang cài, không thì Helm lấy bản mới nhất:

```sh
helm upgrade kubenice oci://ghcr.io/kubenice/charts/kubenice \
  --namespace kubenice-system --version <version> \
  --reset-then-reuse-values --set terminal.enabled=true
```

Không dùng chart thì đặt `KUBENICE_TERMINAL=true`. User trong kubeconfig khi đó cần quyền `create` trên `pods/exec` ở namespace của các project.

## Cấp quyền

Vào **Nền tảng → Cài đặt & cập nhật → Terminal**. Trang này liệt kê ai mở được terminal, ở project nào, nhờ role nào. Bấm **Cấp quyền**, chọn người, rồi chọn container ứng dụng, container database hoặc cả hai. Mỗi loại chọn riêng từng project hoặc mọi project.

| Mở được | Quyền | Role có sẵn |
|---|---|---|
| Container ứng dụng | `apps:terminal` | App terminal, Admin |
| Container database | `databases:terminal` | Database terminal, Admin |

Developer và DBA không có sẵn quyền này. Bỏ quyền lúc người đó đang mở terminal thì trong vòng 15 giây terminal bị đóng.

## Mở terminal

Nút **Mở terminal** nằm ở trang của Pod và bên cạnh từng instance của ứng dụng, database. Terminal hiện ở cuối màn hình và vẫn ở đó khi chuyển sang trang khác. ``Ctrl+` `` để qua lại giữa trang và terminal.

Terminal tự đóng sau 15 phút không gõ gì và cũng không có gì hiện ra, còn lâu nhất là 4 tiếng. Đăng xuất, đóng tab trình duyệt hay KubeNice khởi động lại thì terminal cũng đóng. Mỗi tài khoản mở được 5 cái cùng lúc.

Terminal đóng thì shell cũng thoát, nhưng chương trình đang chạy dở trong đó vẫn chạy tiếp trong container. Không muốn vậy thì bấm `Ctrl+C` dừng nó trước.

Container có `bash` thì KubeNice chạy `bash`, không thì chạy `sh`. Image không có shell nào thì không mở được terminal.

## Những chỗ không bao giờ mở được

- Pod hệ thống, ví dụ của Kubernetes, KubeBlocks, Longhorn
- Container chạm được vào máy chủ: container privileged, container mount thư mục của máy, container dùng chung tiến trình hoặc mạng với máy, và container nằm cạnh mấy loại đó khi Pod dùng chung tiến trình
- Pod backup và restore của database

## Những gì được ghi lại

Audit log ghi `terminal.open` cho mọi lần mở, kể cả lần bị từ chối, và `terminal.close` kèm thời gian mở và lý do đóng. Cả hai đều ghi ai mở, từ địa chỉ nào, vào Pod và container nào. Nội dung gõ vào và hiện ra thì KubeNice không ghi.

## Chạy sau proxy

Terminal dùng WebSocket ở `/api/v1/terminals/`. ingress-nginx và Traefik cho đi qua sẵn. nginx thường thì thêm mấy dòng này:

```nginx
proxy_http_version 1.1;
proxy_set_header Upgrade $http_upgrade;
proxy_set_header Connection "upgrade";
proxy_set_header Host $http_host;
```

KubeNice chỉ nhận terminal mở từ chính trang của nó. Proxy có đổi header `Host` thì đặt `--external-url` thành địa chỉ mọi người vẫn mở.

Mở console qua HTTP thường thì những gì gõ vào terminal đi từ trình duyệt tới KubeNice mà không mã hóa. Lúc mở, terminal có báo điều này.
