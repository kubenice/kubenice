# Cài KubeNice

[English](../install.md) · Tiếng Việt

## Bằng script

```sh
curl -fsSL https://raw.githubusercontent.com/kubenice/kubenice/main/install.sh | sudo sh
```

Server cần có systemd, một trong các bộ quản lý gói apt, dnf, yum hoặc zypper, và ra được internet. Trình duyệt phải vào được port 30080 của server. Script in ra địa chỉ của server trong mạng nội bộ của nó, vào từ bên ngoài thì dùng địa chỉ công khai.

Trên server 8 GB RAM bọn mình dùng để test, cài xong hết 2,5 GB, thêm KubeBlocks nữa thì lên 3,5 GB. Database cần bao nhiêu RAM thì tính thêm bấy nhiêu.

Trên server chưa có Kubernetes, script cài:

- [k3s](https://k3s.io), một bản Kubernetes gọn nhẹ, dùng etcd đi kèm để sau này thêm được server
- [Longhorn](https://longhorn.io), giữ thêm một bản của mỗi volume trên server thứ hai
- KubeNice, kèm chỗ lưu metrics (15 ngày) và log database (7 ngày)

Script cũng tạo user `kubenice` có quyền sudo không cần mật khẩu, kèm SSH key của KubeNice. KubeNice đăng nhập bằng user này để cài KubeBlocks, thêm server và kiểm tra bản vá bảo mật.

Script dừng giữa chừng thì chạy lại, nó làm tiếp từ chỗ dở.

Các cài đặt dưới đây viết ngay trước `sh`:

| Cài đặt | Ý nghĩa |
| --- | --- |
| `KUBECONFIG` | Cài vào cluster của file kubeconfig này. Trên đó chỉ cài KubeNice. Dùng `sh` không kèm `sudo`, vì `sudo` làm mất biến này. |
| `KUBENICE_VERSION` | Bản cần cài, ví dụ `0.2.0`. Không ghi thì lấy bản mới nhất. |
| `KUBENICE_PORT` | Port của console, từ 30000 đến 32767. Chỉ có tác dụng ở lần cài đầu. |
| `KUBENICE_CHART` | Lấy Helm chart ở chỗ khác, ví dụ registry riêng hoặc file `.tgz`. |

Ví dụ:

```sh
curl -fsSL https://raw.githubusercontent.com/kubenice/kubenice/main/install.sh | sudo KUBENICE_PORT=30090 sh
```

### Cài vào cluster có sẵn

`KUBECONFIG` phải là của tài khoản quản trị cluster, và máy phải có `kubectl`. Máy chưa có Helm thì script cài thêm. Cluster cần có storage class mặc định, dữ liệu KubeNice nằm ở đó. Server đang chạy k3s rồi thì không cần `KUBECONFIG`.

## Mấy bước đầu trên console

1. Vào **Nền tảng → Cài đặt & cập nhật**, bấm **Khởi tạo KubeBlocks** rồi chọn engine. Valkey, MariaDB, RustFS, NATS, Memcached và Typesense thì cài sau, ở trang **Engine**. Nếu hộp thoại hỏi địa chỉ server, chạy lệnh ở mục **Chuẩn bị máy đích** trên một server control plane rồi nhập địa chỉ của nó.
2. Tạo project, rồi tạo database trong project đó.
3. Trước khi chạy production, mở **Nền tảng → Cài đặt & cập nhật → Sẵn sàng production**. Trang này liệt kê những gì còn thiếu, chỗ nào sửa được ngay thì có nút sửa.

## Thêm server

1. Vào **Nền tảng → Node → Thêm node**.
2. Chạy lệnh ở mục **Chuẩn bị máy đích** trên server mới, bằng quyền root.
3. Nhập địa chỉ, chọn vai trò và để nguyên ô **Tự động cài gói Linux**.

**Worker** chạy database và ứng dụng. **Control plane (HA)** chạy thêm cả phần điều khiển của Kubernetes, còn **Chỉ voting (etcd)** chỉ góp phiếu cho các server kia. Có ba server thuộc hai loại sau thì hỏng một, cluster vẫn chạy.

Lúc mới có một server, Longhorn báo volume ở trạng thái degraded vì chưa có server thứ hai để đặt bản sao. Volume vẫn dùng bình thường, thêm server thứ hai vào là bản sao được tạo.

## Bằng Helm

Script cũng làm đúng các bước này. Với cluster tự quản lý:

```sh
kubectl create namespace kb-system
helm install kubenice oci://ghcr.io/kubenice/charts/kubenice \
  --namespace kubenice-system --create-namespace \
  --set service.type=NodePort --set service.nodePort=30080 \
  --set metrics.bundled.enabled=true --set logs.bundled.enabled=true \
  --wait --timeout 10m
kubectl get secret --namespace kubenice-system kubenice-admin -o jsonpath='{.data.password}' | base64 -d; echo
```

KubeBlocks sẽ nằm trong `kb-system`. Chart đặt role vào đó nên namespace phải có trước. Lệnh cuối in ra mật khẩu của `admin`.

Chart và image đều công khai. Xem mọi tùy chọn:

```sh
helm show values oci://ghcr.io/kubenice/charts/kubenice
```

## Mở console theo cách khác

**Bằng tên miền.** Cluster có ingress controller, như k3s có sẵn, thì giữ nguyên các giá trị đang dùng và thêm host:

```sh
helm upgrade kubenice oci://ghcr.io/kubenice/charts/kubenice \
  --namespace kubenice-system --reset-then-reuse-values \
  --set ingress.enabled=true --set 'ingress.hosts[0].host=kubenice.example.com' \
  --set 'ingress.hosts[0].paths[0].path=/' --set 'ingress.hosts[0].paths[0].pathType=Prefix'
```

**Qua port như 8080.** Port ngoài khoảng 30000 đến 32767 thì phải tự tạo thêm một Service. Trên k3s, Service này mở port 8080 ở mọi server, và cập nhật KubeNice không đụng tới nó:

```sh
kubectl apply --namespace kubenice-system -f - <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: kubenice-public
spec:
  type: LoadBalancer
  selector:
    app.kubernetes.io/instance: kubenice
    app.kubernetes.io/name: kubenice
  ports:
    - name: http
      port: 8080
      targetPort: http
EOF
```

**Không mở port nào.** Chuyển port về máy mình rồi mở <http://localhost:8080>:

```sh
kubectl port-forward --namespace kubenice-system svc/kubenice 8080:8080
```

## Cập nhật

**Nền tảng → Cài đặt & cập nhật → Cập nhật** cho biết bản đang chạy và bản mới nhất. Cứ 6 tiếng KubeNice tìm bản mới một lần. Bấm **Cập nhật lên** thì KubeNice sao lưu dữ liệu của nó rồi chạy Helm. Console tạm ngừng khoảng một phút. Bản mới không chạy được thì Helm quay về bản cũ và trang này báo lại.

Chạy lại script cài cũng cập nhật như vậy, chỉ khác là không sao lưu trước. Dùng Helm cũng thế:

```sh
helm upgrade kubenice oci://ghcr.io/kubenice/charts/kubenice \
  --namespace kubenice-system --reset-then-reuse-values --atomic
```

Đừng bỏ `--reset-then-reuse-values` (cần Helm 3.14 trở lên). Thiếu nó thì các giá trị đã đặt trở về mặc định, trong đó có thể có storage class, port và encryption key. Không quay về bản cũ hơn được.

Nút cập nhật và nút bật tắt [terminal](terminal.md) dùng ServiceAccount `kubenice-updater`, có quyền quản trị cả cluster. Ai chiếm được KubeNice thì dùng được quyền đó. Muốn bỏ thì đặt `selfUpdate.enabled=false`, khi đó console hiện lệnh để tự chạy. Muốn KubeNice thôi tìm bản mới thì đặt thêm `KUBENICE_UPDATE_CHECK=false` ([toàn bộ cài đặt](configuration.md)).

## SSH key của KubeNice

Private key chỉ nằm trong dữ liệu của KubeNice. **Nền tảng → Cài đặt & cập nhật → Truy cập SSH** cho biết KubeNice có đăng nhập được vào từng server không, còn **Đổi key** thì thay key trên mọi server.

Cài lại KubeNice mà không có dữ liệu cũ thì key cũng mới. Chạy lại lệnh ở mục **Chuẩn bị máy đích** trên mọi server, rồi xóa key cũ khỏi `~kubenice/.ssh/authorized_keys`. Chưa làm thì sẽ gặp lỗi `ssh: unable to authenticate`.

## Gỡ bỏ

```sh
helm uninstall kubenice --namespace kubenice-system
```

Lệnh này xóa dữ liệu của chính KubeNice: tài khoản, audit log, credential đã lưu và SSH key. Nếu sau này còn quay lại thì [tải một bản sao](backup-restore.md) trước đã. Database, KubeBlocks và Longhorn vẫn còn và vẫn chạy.

## Xem thử bằng Docker

Chưa có cluster vẫn mở được console:

```sh
docker run -d --name kubenice -p 8080:8080 \
  -e KUBENICE_COOKIE_SECURE=false \
  -v kubenice-data:/data \
  ghcr.io/kubenice/kubenice:<version>
docker logs kubenice
```

Mở <http://localhost:8080>, đăng nhập bằng `admin` với mật khẩu trong log. Lần đầu phải đổi mật khẩu. Từ đây kết nối vào một cluster có sẵn, hoặc để KubeNice tạo cluster trên một server mà nó vào được bằng SSH.
