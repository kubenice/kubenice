# Hoạt động, user và database bên trong PostgreSQL, MySQL và MariaDB

[English](../database-users.md) · Tiếng Việt

Trang của database PostgreSQL, MySQL và MariaDB có hai tab để xem bên trong. **Hoạt động** cho thấy ai đang kết nối và query nào tốn thời gian. **User** cấp cho mỗi ứng dụng một user và một database riêng, để không ứng dụng nào phải dùng tài khoản `postgres` hay `root`.

KubeNice kết nối qua Kubernetes API bằng tài khoản hệ thống của chính database, nên không cần mở database ra ngoài. Database phải đang chạy.

## Ai làm được gì

| Thao tác | Quyền | Role có sẵn |
|---|---|---|
| Xem user và database | `databases:read` | Viewer, Developer, DBA, Admin |
| Xem session và query chậm | `databases:activity` | Developer, DBA, Admin |
| Xem mật khẩu của user | `databases:credentials` | Developer, DBA, Admin |
| Tạo và xóa user, đổi quyền truy cập, đặt lại mật khẩu | `databases:users` | DBA, Admin |
| Hủy query, ngắt session | `databases:operate` | DBA, Admin |
| Xóa một database | `databases:manage` | DBA, Admin |

## Thống kê query trong MySQL

MySQL chỉ đếm query khi tham số `performance_schema` đang bật, mà KubeBlocks tắt nó với database dưới 8 GiB RAM. Lúc đó **Hoạt động → Query chậm** sẽ báo như vậy. Muốn bật thì đặt `performance_schema` thành `ON` trong tab **Cấu hình**. Database sẽ khởi động lại và từ đó MySQL tốn RAM hơn. Mỗi lần khởi động lại là đếm lại từ đầu.

Khi tham số này tắt, danh sách session vẫn xem được, nhưng MySQL không cho biết session nào đang giữ khóa.

MariaDB cũng tắt sẵn tham số này, RAM bao nhiêu cũng vậy, và cách bật thì giống hệt. Không cần bật, MariaDB vẫn cho biết ai đang khóa một dòng. Còn ai đang khóa cả bảng thì nó không bao giờ cho biết.

PostgreSQL cần extension `pg_stat_statements` trong database `postgres`. KubeBlocks cài sẵn rồi.

## Cấp user riêng cho một ứng dụng

1. Mở database, vào **User → Tạo user**.
2. Gõ tên, ví dụ `shop`. KubeNice tạo user kèm một database mới cùng tên. Tên database đổi được, hoặc chọn một database đã có.
3. Hộp thoại hiện cách kết nối. Mật khẩu được sinh tự động, cất trong một Secret ở namespace của project, và bị xóa cùng database.

Ứng dụng deploy bằng KubeNice thì không phải copy mật khẩu: lúc nối ứng dụng vào database, chọn user này làm tài khoản.

### Database mới cho ứng dụng mới

Mẫu ứng dụng nào cần database, như WordPress, thì tạo được database đi kèm. Trong form, chọn **Tạo database MySQL mới cho ứng dụng này**. Project chưa có database nào dùng được thì mục này đã được chọn sẵn. Tên, RAM và ổ đĩa sửa ngay ở đó.

Bấm **Deploy** một lần là tạo cả database lẫn ứng dụng. Database chạy lên thì KubeNice tạo user cho ứng dụng, sau đó ứng dụng tự khởi động, nên đóng trang cũng được. Trong lúc chờ, trang của ứng dụng cho biết nó đang đợi database nào.

Thao tác này cần `apps:manage`, `databases:manage`, `databases:users` và `databases:credentials`. Trong các role có sẵn chỉ Admin có đủ cả bốn. Database mới có một bản và chưa đặt lịch backup, cả hai đều đổi được ở trang của nó. Xóa ứng dụng thì database vẫn còn.

Quyền của user trên một database có hai loại:

- **Toàn quyền** tạo, sửa, xóa được bảng và dữ liệu. Ở PostgreSQL, chỉ user được tạo cùng database mới có quyền này.
- **Chỉ đọc** đọc được mọi thứ, kể cả bảng mà chủ database tạo sau này.

User và quyền tạo bằng SQL client cũng hiện trong danh sách. Quyền nào không khớp hai loại trên thì KubeNice ghi là tùy chỉnh và không gỡ. Ở MariaDB, quyền cấp cho role `PUBLIC` cũng tính vào đây, vì user nào cũng có role đó.

Đặt lại mật khẩu xong, ứng dụng vẫn dùng mật khẩu cũ cho tới khi khởi động lại.

Với MySQL chạy sau ProxySQL, KubeNice liệt kê được user nhưng không sửa được, vì ProxySQL giữ danh sách riêng.

## Xóa user hoặc database

Cả hai đều bắt gõ lại tên, và đều ngắt những session còn đang mở. Với cụm MariaDB thì ngắt trên mọi server. KubeNice không cho xóa user khi còn ứng dụng trong project đang dùng nó. Ở PostgreSQL, user còn sở hữu database hay bất cứ thứ gì khác thì cũng chưa xóa được.

Xóa database là mất dữ liệu, chỉ backup mới lấy lại được. Khi chính sách xoá của database là `DoNotTerminate` thì KubeNice từ chối.

## Sau khi restore

Bản backup có user và mật khẩu tại thời điểm backup, nhưng không có các Secret mà KubeNice giữ. Ở database vừa restore, các user vẫn đăng nhập được bằng mật khẩu đó, còn tab **User** cho thấy KubeNice không có mật khẩu của họ. Đặt lại mật khẩu cho user để lưu cái mới, rồi nối ứng dụng vào user đó trong database vừa restore.

Database gốc và các Secret của nó không bị ảnh hưởng.
