# Going back to a point in time

English · [Tiếng Việt](vi/point-in-time.md)

Someone drops a table at 10:42. If point-in-time recovery was on, you can have the database as it was at 10:41:59, in a new database next to the old one. With daily backups alone you go back to last night's.

KubeNice takes full backups on a schedule. In between, a small pod copies every change to the same backup repository. A restore starts from a full backup and replays the changes up to the second you choose.

## Which databases can do it

| Database | Versions tried | Newest changes you can lose |
|---|---|---|
| MySQL | 8.0, 8.4 | 5 minutes |
| MariaDB, one server or Galera | 10.11, 11.4, 11.8 | 1 minute |
| PostgreSQL | 12, 14, 15, 16, 17, 18 | 10 minutes with `archive-wal`, 30 minutes with `wal-g-archive` (tried on 16) |
| MongoDB, replica set, with `dump` backups | 4.4, 5.0, 6.0, 7.0, 8.0 | 5 minutes |
| Redis | 7.0, 7.2, 7.4, 8.0, 8.2, 8.4 | 1 minute |

The last column matters when the whole server is gone, with its disk. After a mistake such as a `DROP`, nothing is lost: wait until the change is copied, then restore to the second before it.

"Tried" means that we wrote rows with binary values, dropped the table, restored to the second before and compared every row. We did the same after killing the pod that copies, after another instance had become the primary, and after turning point-in-time recovery off and on again.

KubeNice carries these results and compares them with the backup scripts on your cluster. For a version or a script we have not tried, the form says so. Restore once into a new database before you rely on it. What we saw fail cannot be chosen, and the form gives the reason.

These ways cannot be chosen:

- Redis 6 and older. Redis writes the time of its changes only from version 7.0.
- MongoDB replica sets with `datafile` backups and `archive-oplog`. The backup can miss the newest data. Use `dump`.
- MongoDB replica sets with `pbm-pitr` on any backup but `pbm-physical`.
- Sharded MongoDB with `archive-oplog`. It copies the changes of the config servers only, not those of the shards.

These can be chosen but are marked as not tried: MySQL 5.7, MySQL with Orchestrator or incremental backups, PostgreSQL with `wal-g` on versions other than 16, MongoDB with `pbm-pitr`, and every database with `volume-snapshot` backups. Redis needs no full backup, so this does not concern it.

These can only go back to a full backup: MySQL Group Replication, Redis Cluster, Valkey, Kafka, NATS, Memcached, Typesense, MinIO and RustFS.

## Turn it on

You need a backup repository and the permission `backups:manage`.

For a new database, choose **Every day and every change** under **Backups**. For one that exists, open its **Backups** tab, choose **Edit settings** and turn on **Point-in-time recovery**. KubeNice chooses the method that fits.

You can restore to a point in time once the next full backup is done. Choose **Back up now** if you do not want to wait for it. Redis needs no full backup for this.

The tab then says until when you can restore, how much could be lost and how far back you can go. Backups have to be kept for longer than the time between two full ones. With one full backup a week kept for 7 days, there would be days without any backup to start from, so KubeNice refuses such settings.

## Restore after a mistake

You need the permission `backups:restore`. The old database stays as it is.

1. Find out when it happened, to the second if you can. If the application keeps doing damage, stop it.
2. Open the **Backups** tab of the database and choose **Restore to a point in time**.
3. Enter the last second before the mistake. If that is later than the latest time offered, wait a few minutes until the change is copied.
4. Give the new database a name and choose **Restore**.
5. Wait for the message **The restore has ended** on the page of the new database. If you open the page later, the restore has ended when nothing at the top says **Restoring** any more. Do not connect applications before that. KubeBlocks calls the database `Running` while changes are still being replayed.
6. Look at the data. Then copy what was lost back into the old database, or point the application at the new one, which has an address of its own.

If the replay fails, the page says so and gives the reason. The new database then holds only the full backup, or a part of the changes. KubeBlocks changes nothing about such a database any more: you can read it, but not resize or upgrade it. **Restore again** starts over with the same time. Then delete the failed one.

## When the copying stops

The alert **Change copying (PITR) stalled** fires when the pod that copies has been down for half an hour. For MySQL, MariaDB and PostgreSQL it also fires when the pod runs, but nothing has reached the repository for an hour and a half although the database was written to. A database that nobody writes to does not trigger it. You can change these times under **Alerts**.

Look at the backup repository first: it may be full, or its password may have changed. Once changes are copied again, choose **Back up now**. The copied changes may have a gap, and a new full backup starts after it.

The pod that copies reads the disk of an instance. If that instance has to move to another server, the pod can keep the disk on the old one, and the instance does not start. The page of the database then names the pod. Delete it, and the disk is free:

```sh
kubectl -n <namespace> delete pod <pod>
```

The pod comes back by itself and follows the instance.

If you turn point-in-time recovery off, the changes made meanwhile are not copied. After turning it on again, you can go back as far as the first full backup from then on.
