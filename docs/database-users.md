# Activity, users and databases inside PostgreSQL, MySQL and MariaDB

English · [Tiếng Việt](vi/database-users.md)

The page of a PostgreSQL, MySQL or MariaDB database has two tabs that look inside it. **Activity** shows who is connected and which queries take the time. **Users** gives each application its own user and database, so that none of them has to connect as `postgres` or `root`.

KubeNice connects through the Kubernetes API with the database's own system account, so the database does not have to be exposed. It must be running.

## Who may do what

| Action | Permission | Built-in roles |
|---|---|---|
| See users and databases | `databases:read` | Viewer, Developer, DBA, Admin |
| See sessions and slow queries | `databases:activity` | Developer, DBA, Admin |
| Reveal a user's password | `databases:credentials` | Developer, DBA, Admin |
| Create and delete users, change their access, reset passwords | `databases:users` | DBA, Admin |
| Cancel a query, end a session | `databases:operate` | DBA, Admin |
| Drop a database | `databases:manage` | DBA, Admin |

## Query statistics in MySQL

MySQL counts queries only while its parameter `performance_schema` is on, and KubeBlocks turns it off for databases with less than 8 GiB of memory. **Activity → Slow queries** then says so. To turn it on, set `performance_schema` to `ON` in the **Configuration** tab. This restarts the database, and MySQL uses more memory afterwards. Counting starts at zero after every restart.

While it is off you still see the sessions, but MySQL does not say which one holds a lock.

In MariaDB it is off too, whatever the memory, and is turned on in the same way. MariaDB doesn't need it to say who holds the lock on a row. It never says who holds the lock on a whole table.

PostgreSQL needs the extension `pg_stat_statements` in the database `postgres`. KubeBlocks installs it.

## Give an application its own user

1. Open the database, then **Users → Create user**.
2. Type a name, such as `shop`. KubeNice creates the user together with a new database of the same name. You can change the database's name, or choose one that exists.
3. The dialog then shows how to connect. The password is generated and kept in a Secret in the project's namespace, which is deleted with the database.

For an application deployed with KubeNice you do not have to copy the password: choose the user as the account when you bind the application to the database.

### A new database for a new application

An application template that needs a database, such as WordPress, can bring it along. In its form choose **New MySQL database for this application**, or leave it: it is already chosen when the project has no database the application could use. You can change the name, the memory and the disk there.

One **Deploy** creates the database and the application. KubeNice creates the application's user once the database runs, and the application starts by itself after that, so you can close the page. Until then the application's page says which database it waits for.

This needs `apps:manage`, `databases:manage`, `databases:users` and `databases:credentials`. Of the built-in roles only Admin has all four. The new database has one copy and no scheduled backups; both can be changed on its own page. Deleting the application keeps the database.

A user has one of two kinds of access to a database:

- **Full** can create, change and delete its tables and data. In PostgreSQL only the user a database was created for can have it.
- **Read** can read everything, including tables the database's owner creates later.

Users and access made in a SQL client are listed too. KubeNice shows access it cannot call full or read as custom, and does not remove it. In MariaDB this includes what the role `PUBLIC` may do, because every user has it.

After you reset a password, applications keep using the old one until they restart.

MySQL databases that run behind ProxySQL list their users, but you cannot change them in KubeNice, because ProxySQL keeps its own list.

## Delete a user or a database

Both ask you to type the name, and both end the sessions that are still open, in a MariaDB cluster on every server. KubeNice refuses to delete a user while an application in the project is bound to it, and in PostgreSQL also while it owns a database or anything else.

Dropping a database deletes its data, and only a backup brings it back. It is refused while the database's termination policy is `DoNotTerminate`.

## After a restore

A backup contains the users and their passwords from the time it was made, but not the Secrets KubeNice keeps. In the restored database the users can log in with those passwords, and the **Users** tab shows that KubeNice does not have them. Reset a user's password to store a new one, then bind applications to that user in the restored database.

The original database and its Secrets are not affected.
