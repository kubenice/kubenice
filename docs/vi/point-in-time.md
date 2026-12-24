# Quay lại một thời điểm

[English](../point-in-time.md) · Tiếng Việt

10h42 có người lỡ tay xoá một bảng. Nếu đã bật point-in-time recovery thì lấy lại được database đúng như lúc 10h41 phút 59 giây, nằm trong một database mới cạnh cái cũ. Chỉ backup hằng ngày thì phải quay về bản tối qua.

KubeNice backup đầy đủ theo lịch. Giữa hai lần đó, một pod nhỏ copy mọi thay đổi lên cùng backup repository. Khi restore, nó lấy một bản backup đầy đủ rồi replay các thay đổi tới đúng giây đã chọn.

## Database nào làm được

| Database | Version đã thử | Thay đổi gần nhất có thể mất |
|---|---|---|
| MySQL | 8.0, 8.4 | 5 phút |
| MariaDB, một server hoặc Galera | 10.11, 11.4, 11.8 | 1 phút |
| PostgreSQL | 12, 14, 15, 16, 17, 18 | 10 phút với `archive-wal`, 30 phút với `wal-g-archive` (đã thử trên 16) |
| MongoDB, replica set, backup bằng `dump` | 4.4, 5.0, 6.0, 7.0, 8.0 | 5 phút |
| Redis | 7.0, 7.2, 7.4, 8.0, 8.2, 8.4 | 1 phút |

Cột cuối chỉ đáng lo khi mất cả server lẫn ổ đĩa. Còn lỡ tay `DROP` thì không mất gì, chờ thay đổi đó copy xong rồi restore về đúng giây trước nó.

"Đã thử" nghĩa là chúng tôi ghi dữ liệu có cả giá trị nhị phân, xoá bảng, restore về giây ngay trước đó rồi so từng dòng. Bài này còn làm lại sau khi giết pod copy, sau khi instance khác lên làm primary, và sau khi tắt rồi bật lại point-in-time recovery.

KubeNice mang theo kết quả này và so với script backup đang có trên cluster. Version hoặc script nào chưa thử thì form nói rõ là chưa thử, nên restore một lần ra database mới rồi hãy trông cậy vào nó. Cái nào thử thấy hỏng thì không chọn được, form ghi lý do.

Mấy kiểu sau không chọn được:

- Redis 6 trở xuống. Từ 7.0 Redis mới ghi lại giờ của từng thay đổi.
- MongoDB replica set backup bằng `datafile` đi với `archive-oplog`. Bản backup có thể thiếu dữ liệu mới nhất. Dùng `dump` thay vào.
- MongoDB replica set dùng `pbm-pitr` mà backup đầy đủ không phải `pbm-physical`.
- MongoDB sharded với `archive-oplog`. Nó chỉ copy thay đổi của config server, không copy của các shard.

Mấy kiểu sau vẫn chọn được nhưng form ghi là chưa thử: MySQL 5.7, MySQL có Orchestrator hoặc backup incremental, PostgreSQL dùng `wal-g` ở version khác 16, MongoDB dùng `pbm-pitr`, và mọi database backup bằng `volume-snapshot`. Redis không cần bản đầy đủ nên không dính chỗ này.

Mấy loại sau chỉ quay về được bản backup đầy đủ: MySQL Group Replication, Redis Cluster, Valkey, Kafka, NATS, Memcached, Typesense, MinIO và RustFS.

## Bật lên

Cần có backup repository và quyền `backups:manage`.

Database mới thì ở phần **Backup** chọn **Mỗi ngày và mọi thay đổi**. Database đang chạy thì mở tab **Backups**, bấm **Sửa cài đặt** rồi bật **Point-in-time recovery**. Phương thức nào hợp thì KubeNice tự chọn.

Backup đầy đủ lần tới xong thì mới restore về một thời điểm được. Không muốn chờ thì bấm **Backup ngay**. Riêng Redis không cần bản đầy đủ.

Từ đó tab này cho biết restore được muộn nhất tới lúc nào, có thể mất bao nhiêu và quay lại được bao xa. Backup phải giữ lâu hơn khoảng cách giữa hai lần backup đầy đủ. Mỗi tuần backup một lần mà chỉ giữ 7 ngày thì sẽ có ngày không còn bản nào để bắt đầu, nên KubeNice không cho lưu cài đặt kiểu đó.

## Restore khi lỡ tay

Cần quyền `backups:restore`. Database cũ vẫn giữ nguyên.

1. Tìm xem chuyện xảy ra lúc nào, tới từng giây thì càng tốt. Ứng dụng còn đang ghi bậy thì tắt nó trước.
2. Mở tab **Backups** của database, bấm **Restore về một thời điểm**.
3. Nhập giây cuối cùng trước khi lỡ tay. Nếu giờ đó muộn hơn mốc muộn nhất đang có thì chờ vài phút cho thay đổi copy xong.
4. Đặt tên cho database mới rồi bấm **Restore**.
5. Chờ trang của database mới báo **Restore xong rồi**. Lúc sau mới mở trang thì xem đầu trang, không còn dòng **Đang restore** là xong. Trước lúc đó đừng cho ứng dụng kết nối, vì KubeBlocks báo `Running` ngay cả khi thay đổi còn đang replay.
6. Xem lại dữ liệu. Sau đó copy phần bị mất về database cũ, hoặc cho ứng dụng trỏ sang database mới, nó có địa chỉ riêng.

Replay lỗi thì trang đó báo lỗi kèm lý do, và database mới chỉ có dữ liệu của bản backup đầy đủ, hoặc thêm một phần thay đổi. KubeBlocks không đụng tới database này nữa: đọc thì được, còn resize hay nâng version thì không. Bấm **Restore lại** để làm lại với đúng thời điểm cũ, xong thì xoá cái hỏng đi.

## Khi pod copy bị dừng

Cảnh báo **Copy thay đổi (PITR) bị dừng** xuất hiện khi pod copy chết nửa tiếng. Riêng MySQL, MariaDB và PostgreSQL thì pod còn chạy cũng báo, nếu database có người ghi mà một tiếng rưỡi không có gì lên repository. Database không ai ghi gì thì không bị báo. Muốn đổi mấy mốc này thì vào **Cảnh báo**.

Xem backup repository trước, có thể nó đầy hoặc bị đổi mật khẩu. Khi copy chạy lại rồi thì bấm **Backup ngay**: đoạn vừa dừng có thể bị hổng, bản đầy đủ mới sẽ bắt đầu từ sau chỗ hổng.

Pod copy đọc ổ đĩa của một instance. Khi instance đó phải chuyển sang server khác, pod có thể vẫn giữ ổ đĩa ở server cũ và instance không khởi động được. Lúc này trang của database ghi tên pod. Xoá pod đi thì ổ đĩa được nhả ra:

```sh
kubectl -n <namespace> delete pod <pod>
```

Pod tự chạy lại và đi theo instance.

Tắt point-in-time recovery thì thay đổi trong lúc tắt không được copy. Bật lại rồi thì chỉ quay về được tới bản backup đầy đủ đầu tiên kể từ lúc đó.
