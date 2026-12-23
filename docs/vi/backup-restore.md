# Backup và restore KubeNice

[English](../backup-restore.md) · Tiếng Việt

Trang này nói về dữ liệu của chính KubeNice. Backup của các database là chuyện khác: chúng nằm ở các backup repository đặt trong console.

## KubeNice tự làm những gì

Cứ 24 giờ KubeNice ghi một bản sao dữ liệu của nó và giữ 7 bản mới nhất trong `backups/`, bên trong thư mục dữ liệu `/data`. Volume sắp đầy thì nó giữ ít hơn. Mỗi bản sao là một file SQLite đặt tên theo giờ UTC, ví dụ `kubenice-20261222T100509Z.db`.

**Nền tảng → Cài đặt & cập nhật → Bản sao dữ liệu KubeNice** liệt kê các bản sao. **Sao lưu ngay** tạo một bản tức thì, ví dụ trước khi thay đổi gì đó rủi ro. **Tải về** lưu một bản về máy mình. Cả hai cần quyền `platform:manage` và được ghi vào audit log.

Các bản sao nằm cùng volume với dữ liệu gốc. Chúng có ích khi dữ liệu hỏng hoặc ai đó làm nhầm. Mất cả volume thì chỉ còn bản đã tải về, nên hãy tải định kỳ và cất ở chỗ khác.

Trong bản sao có:

- tài khoản, hash mật khẩu, vai trò và project
- cài đặt, quy tắc cảnh báo và khung giờ bảo trì
- audit log
- credential đã lưu (SSH key, kubeconfig, join token, credential của ứng dụng), ở dạng mã hóa

Trong bản sao không có:

- encryption key
- secret của các kênh thông báo, nằm trong Kubernetes Secret `<release>-notification-channels`
- các database, backup của chúng, hay bất cứ thứ gì khác trong cluster

Giữ bản sao cẩn thận như file mật khẩu: ai có nó là đọc được danh sách tài khoản và audit log.

## Lưu encryption key

**Không có encryption key thì không đọc được credential trong bản sao.** Key không nằm trong bản sao nào, kể cả bản tải về. Lưu nó một lần vào trình quản lý mật khẩu hoặc chỗ an toàn khác, tách khỏi các bản sao.

Các lệnh trong trang này dùng những biến sau. Release hoặc namespace của mình tên khác thì sửa lại:

```sh
NS=kubenice-system
RELEASE=kubenice
DEPLOY=kubenice
PVC=kubenice
```

`DEPLOY` và `PVC` trùng tên release nếu tên đó có chứa `kubenice`, còn không thì cả hai là `<release>-kubenice`. Nếu dùng `persistence.existingClaim` thì `PVC` là tên của claim đó.

Xem bản cài của mình đang dùng key nào:

```sh
kubectl get deployment --namespace "$NS" "$DEPLOY" \
  -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="KUBENICE_SECRET_KEY")].valueFrom.secretKeyRef.name}'; echo
```

Lệnh in ra một cái tên thì key nằm trong Secret đó (giá trị `secretKey.existingSecret`). Lưu ra file:

```sh
kubectl get secret --namespace "$NS" <printed-name> -o jsonpath='{.data.secretKey}' | base64 -d > kubenice-master.key
```

Lệnh in ra dòng trống thì chưa ai đặt key. Khi đó KubeNice tự sinh một key ở lần chạy đầu và giữ trong `/data/master.key`, trên volume dữ liệu. Image của KubeNice không có shell nên phải đọc file qua một pod phụ trên cùng node:

```sh
NODE=$(kubectl get pod --namespace "$NS" \
  -l "app.kubernetes.io/name=kubenice,app.kubernetes.io/instance=$RELEASE" \
  -o jsonpath='{.items[0].spec.nodeName}')

kubectl apply --namespace "$NS" -f - <<EOF_POD
apiVersion: v1
kind: Pod
metadata:
  name: kubenice-key
spec:
  nodeName: $NODE
  restartPolicy: Never
  securityContext:
    runAsNonRoot: true
    runAsUser: 65532
    runAsGroup: 65532
    fsGroup: 65532
    seccompProfile:
      type: RuntimeDefault
  containers:
    - name: shell
      image: busybox:1.37
      command: ["sleep", "3600"]
      securityContext:
        allowPrivilegeEscalation: false
        capabilities:
          drop: ["ALL"]
      volumeMounts:
        - name: data
          mountPath: /data
          readOnly: true
  volumes:
    - name: data
      persistentVolumeClaim:
        claimName: $PVC
EOF_POD

kubectl wait --namespace "$NS" --for=condition=Ready pod/kubenice-key --timeout=2m
kubectl exec --namespace "$NS" kubenice-key -- cat /data/master.key > kubenice-master.key
kubectl delete pod --namespace "$NS" kubenice-key
```

Cả hai trường hợp đều nhớ kiểm tra `kubenice-master.key` không rỗng, rồi chuyển nó vào chỗ an toàn.

## Trước khi restore

- Cần có bản sao, encryption key và đúng version KubeNice đã tạo ra bản sao. Chạy đúng version đó với bản sao trước, cập nhật sau. Version cũ hơn không mở được dữ liệu do version mới ghi.
- Restore đưa toàn bộ KubeNice về trạng thái lúc đó. Tài khoản, cài đặt và audit log có sau thời điểm ấy sẽ mất, mọi người đăng nhập bằng mật khẩu của lúc đó.
- Database và ứng dụng trong cluster không bị đụng tới.
- Nếu SSH key của KubeNice đã đổi sau khi tạo bản sao thì các node không nhận key cũ nữa. Chạy lại lệnh ở mục **Chuẩn bị máy đích** trên từng node.

## Restore

Chạy các lệnh này trên máy có `kubectl` và `helm`, trong thư mục chứa bản sao và cả `kubenice-master.key` nếu cần tới. Đặt bốn biến ở mục [Lưu encryption key](#lưu-encryption-key) và tên file của bản sao:

```sh
COPY=kubenice-20261222T100509Z.db
```

### 1. Cài đúng version cũ, nếu đã mất volume hoặc release

KubeNice còn cài và volume còn thì bỏ qua bước này.

Nếu trước đây key nằm trong Secret mà Secret đó đã mất thì tạo lại trước, đúng tên ghi ở `secretKey.existingSecret`:

```sh
kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f -
kubectl create secret generic --namespace "$NS" <secret-name> --from-file=secretKey=kubenice-master.key
```

Release mất rồi thì cài lại đúng version đó, theo cách đã cài lần đầu. Bằng script:

```sh
curl -fsSL https://raw.githubusercontent.com/kubenice/kubenice/main/install.sh | sudo KUBENICE_VERSION=<version> sh
```

Nếu có giá trị riêng, như `secretKey.existingSecret`, thì cài [bằng Helm](install.md#bằng-helm), đưa lại các giá trị đó kèm `--version <version>`.

Release vẫn còn (`helm list --namespace "$NS"`), chỉ mất volume claim, thì để Helm tạo lại claim:

```sh
helm upgrade "$RELEASE" oci://ghcr.io/kubenice/charts/kubenice \
  --namespace "$NS" --version <version> --reset-then-reuse-values
```

Bản mới chạy lên với dữ liệu trống. Các bước tiếp theo sẽ thay phần đó.

### 2. Dừng KubeNice

```sh
kubectl scale deployment --namespace "$NS" "$DEPLOY" --replicas=0
kubectl wait --namespace "$NS" --for=delete pod \
  -l "app.kubernetes.io/name=kubenice,app.kubernetes.io/instance=$RELEASE" --timeout=2m
```

### 3. Mở volume bằng một pod phụ

```sh
kubectl apply --namespace "$NS" -f - <<EOF_POD
apiVersion: v1
kind: Pod
metadata:
  name: kubenice-restore
spec:
  restartPolicy: Never
  securityContext:
    runAsNonRoot: true
    runAsUser: 65532
    runAsGroup: 65532
    fsGroup: 65532
    seccompProfile:
      type: RuntimeDefault
  containers:
    - name: shell
      image: busybox:1.37
      command: ["sleep", "86400"]
      securityContext:
        allowPrivilegeEscalation: false
        capabilities:
          drop: ["ALL"]
      volumeMounts:
        - name: data
          mountPath: /data
  volumes:
    - name: data
      persistentVolumeClaim:
        claimName: $PVC
EOF_POD

kubectl wait --namespace "$NS" --for=condition=Ready pod/kubenice-restore --timeout=5m
```

Chưa tải bản sao nào về mà volume vẫn còn thì liệt kê các bản trên đó, đặt `COPY` thành bản cần dùng rồi lấy về:

```sh
kubectl exec --namespace "$NS" kubenice-restore -- ls -l /data/backups
kubectl exec --namespace "$NS" kubenice-restore -- cat "/data/backups/$COPY" > "$COPY"
```

### 4. Đưa bản sao lên volume

```sh
kubectl cp "$COPY" "$NS/kubenice-restore:/data/restore.db"
```

Đừng dùng `kubectl exec -i ... < file` để gửi: file có thể bị cụt mà không báo lỗi.

Volume đầy thì xóa bớt bản sao không cần rồi gửi lại:

```sh
kubectl exec --namespace "$NS" kubenice-restore -- rm /data/restore.db /data/backups/<old-copy>.db
```

### 5. Đặt bản sao vào đúng chỗ

Lệnh này so file trên volume với file của mình trước, khác nhau thì dừng, chưa có gì thay đổi và làm lại bước 4 được. Giống nhau thì nó chuyển dữ liệu hiện tại, cùng các file `-wal` và `-shm`, vào thư mục `before-restore-<time>` trên volume rồi đặt bản sao vào chỗ cũ. Nó cũng dời luôn dấu đánh dấu của lần cập nhật dở dang, vì để lại thì lần khởi động sau có thể ghi đè dữ liệu vừa restore.

```sh
kubectl exec --namespace "$NS" kubenice-restore -- sh -c '
set -eu
cd /data
if [ "$(cksum < restore.db)" != "$1" ]; then
  echo "restore.db did not arrive complete: repeat step 4" >&2
  exit 1
fi
old="before-restore-$(date +%Y%m%d%H%M%S)"
mkdir -m 700 "$old"
for f in kubenice.db kubenice.db-wal kubenice.db-shm updates/pending.json; do
  if [ -e "$f" ]; then mv "$f" "$old/"; fi
done
if [ -e master.key ]; then cp -p master.key "$old/"; fi
chmod 600 restore.db
mv restore.db kubenice.db
ls -l kubenice.db
' sh "$(cksum < "$COPY")"
```

### 6. Đặt file key vào đúng chỗ

Bỏ qua bước này khi key nằm trong Secret (`secretKey.existingSecret`), hoặc khi restore lên chính volume đã tạo ra bản sao, vì file key vẫn còn ở đó.

```sh
kubectl cp kubenice-master.key "$NS/kubenice-restore:/data/master.key"
kubectl exec --namespace "$NS" kubenice-restore -- chmod 600 /data/master.key
```

### 7. Chạy lại KubeNice

```sh
kubectl delete pod --namespace "$NS" kubenice-restore
kubectl scale deployment --namespace "$NS" "$DEPLOY" --replicas=1
kubectl rollout status deployment --namespace "$NS" "$DEPLOY" --timeout=5m
```

Làm tiếp phần [Kiểm tra kết quả](#kiểm-tra-kết-quả).

## Kiểm tra kết quả

1. Đăng nhập bằng tài khoản và mật khẩu của thời điểm tạo bản sao. Mật khẩu admin mà lần cài mới sinh ra không dùng được, vì tài khoản lấy từ bản sao.
2. Mở **Nền tảng → Cài đặt & cập nhật → Truy cập SSH**. KubeNice vào được các node nghĩa là credential đọc được và key đúng.
3. KubeNice không chạy và log có dòng `decrypt stored cluster`, hoặc credential không dùng được, nghĩa là nó đang chạy với key khác. Đặt đúng key rồi khởi động lại.
4. Trên cluster mới, nhập lại secret của các kênh thông báo.

Mọi thứ ổn thì xóa thư mục `before-restore-<time>`. Nó chiếm chỗ trên volume và còn giữ tài khoản với key cũ. Dừng KubeNice và mở lại volume (bước 2 và 3), xóa thư mục rồi chạy lại KubeNice (bước 7):

```sh
kubectl exec --namespace "$NS" kubenice-restore -- sh -c 'rm -r /data/before-restore-*'
```
