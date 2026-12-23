# Khi một server chết

[English](../node-failure.md) · Tiếng Việt

Server mất điện khoảng 45 giây thì Kubernetes báo node Not Ready. Thêm năm phút nữa, nó chạy lại ứng dụng trên node khác. Instance database thì không tự chuyển: pod nằm mãi ở `Terminating` trên node đã chết, vì Kubernetes không phân biệt được máy đã tắt với máy chỉ mất mạng. Nếu database chỉ có đúng instance đó thì nó ngừng chạy cho tới khi có người xác nhận máy đã tắt.

Không cần chờ đủ năm phút. Node vừa Not Ready là đưa được mọi thứ trên đó sang node khác từ console.

## Đưa mọi thứ chạy lại

Cần quyền `platform:operate` và ít nhất một node khác còn nhận workload.

1. Chắc chắn là máy đã tắt nguồn. Còn nghi ngờ thì rút điện hoặc tắt hẳn máy ảo.
2. Vào **Nền tảng → Node** rồi chọn node đó. Trang của database bị ảnh hưởng cũng có link tới đây.
3. Bấm **Chạy lại trên node khác**, tích ô xác nhận máy đã tắt hẳn rồi xác nhận.

**Tuyệt đối không xác nhận khi máy còn chạy.** Khi đó một database có thể chạy trên hai node, cùng ghi vào một chỗ dữ liệu, và thay đổi sẽ mất. KubeNice từ chối nếu máy còn trả lời ở port SSH hoặc port 10250, và cả khi nó không liên lạc được với các node còn lại. Máy còn chạy nhưng bị cô lập khỏi mạng thì KubeNice không nhận ra được, phải tự kiểm tra.

KubeNice đặt taint `node.kubernetes.io/out-of-service` của Kubernetes lên node. Các pod rời node trong vài giây rồi chạy lại ở node khác. Database dùng lại được khi node mới tải xong image và database khởi động xong.

Volume chỉ nằm trên node đã chết, ví dụ thuộc class `local-path`, thì không chuyển đi được. Hộp thoại ghi tên những volume này, pod nào dùng chúng thì phải chờ máy sống lại.

## Đưa node trở lại

Máy chạy lại thì trang của node sẽ báo. Chưa bấm **Đưa node trở lại** thì chưa có gì chạy trên node đó.

Không dùng console thì hai bước trên là:

```sh
kubectl taint node <node> node.kubernetes.io/out-of-service=nodeshutdown:NoExecute
kubectl taint node <node> node.kubernetes.io/out-of-service-
```

`kubectl` không kiểm tra xem máy còn chạy hay không.

## Trường hợp không cứu được

Mọi cách trên đều cần control plane còn hoạt động. Nếu node control plane duy nhất chết, hoặc có hai mà chết một, cluster không chạy lại được gì ở chỗ khác cho tới khi máy đó sống lại.
