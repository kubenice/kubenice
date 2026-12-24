<p align="center"><img src="docs/images/logo.svg" width="96" alt=""></p>
<h1 align="center">KubeNice</h1>
<p align="center"><b>Your own database cloud, on servers you own.</b><br>PostgreSQL, MySQL, Redis and the apps that use them, run from one web page.</p>
<p align="center"><a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0-2350c4" alt="Licence: Apache-2.0"></a> <img src="https://img.shields.io/badge/status-alpha-f59e0b" alt="Status: alpha"></p>
<p align="center">English · <a href="README.vi.md">Tiếng Việt</a></p>
<p align="center"><a href="#install">Install</a> · <a href="#what-you-can-do-with-it">Features</a> · <a href="docs/install.md">Documentation</a> · <a href="https://github.com/kubenice/kubenice/issues">Issues</a></p>

![Creating a PostgreSQL database in the KubeNice console](docs/images/create-en.png)

KubeNice works much like Amazon RDS, on your own Linux servers. Answer three questions, and a few minutes later you have a PostgreSQL with a standby. Back it up on a schedule, open it to the outside, see which queries keep it busy. Deploy your app next to it and KubeNice connects the two, so nobody copies a password.

It all runs on Kubernetes. The installer sets that up, and you can use KubeNice without knowing it.

## Install

On a Linux server with systemd:

```sh
curl -fsSL https://raw.githubusercontent.com/kubenice/kubenice/main/install.sh | sudo sh
```

On our test server, with 8 GB of memory, this takes about three minutes. It ends with your address and password:

```
KubeNice is ready.

  Open       http://192.0.2.10:30080
  User       admin
  Password   <generated for you>
```

Your first database is three steps away:

1. Sign in, open **Platform → Setup & updates**, choose **Initialize KubeBlocks** and tick the engines you want.
2. Create a project.
3. Choose **Create database**.

To update later, run the same command again or use the button in the console.

### On a cluster you already have

Point the script at your cluster. It installs KubeNice with Helm and leaves the rest alone:

```sh
curl -fsSL https://raw.githubusercontent.com/kubenice/kubenice/main/install.sh | KUBECONFIG=$HOME/.kube/config sh
```

You can read [the script](https://github.com/kubenice/kubenice/blob/main/install.sh) before you run it. [Installing KubeNice](docs/install.md) covers everything else: Helm by hand, a domain name, more servers, removing it, and a look around with Docker.

## What you can do with it

![PostgreSQL, MySQL, Redis, MongoDB, MariaDB, Valkey, Kafka, NATS, Memcached, Typesense, MinIO and RustFS](docs/images/engines.png)

### Run databases from a form

Create any of the twelve engines above without writing YAML. Scale it, switch to a replica, grow its volume or upgrade it, and leave what can wait for a weekly maintenance window. Another 34 engines, ClickHouse and Elasticsearch among them, can be installed for people who write KubeBlocks manifests.

Back up on a schedule and restore into a new database. PostgreSQL, MySQL, MariaDB, MongoDB and Redis can also [go back to a point in time](docs/point-in-time.md), such as the second before a table was dropped.

### Find out why it is slow

![The slowest queries of a PostgreSQL database](docs/images/database-en.png)

Every database comes with charts and logs. For PostgreSQL, MySQL and MariaDB the console also shows who is connected, which session blocks the others and which queries take the time. You can cancel a query right there. Alerts go to Telegram or a webhook.

### Run your apps beside it

![The catalog of app templates](docs/images/templates-en.png)

Start from 33 templates such as WordPress, n8n, Grafana and Vaultwarden. If the app needs a database, the same form creates one. You can also bring an image, a Helm chart, a Compose file or your own YAML.

Or connect a Git repository: each push to your branch goes live. If the new version is not healthy, the last working one comes back.

### Lose a server without losing data

Add servers from the console, and every volume gets a copy on a second one. When a server dies, apps start again elsewhere, and the console walks you through bringing back a database that had only one instance.

### Share it with your team

Projects and roles decide who sees and changes what, and the audit log keeps every change. The console is in English and Vietnamese. It loads no fonts, scripts or analytics from other sites, so it also works on a closed network.

## Good to know

- KubeNice is alpha. Things may still change between versions.
- Your databases do not depend on it. They are [KubeBlocks](https://github.com/apecloud/kubeblocks) resources in your own cluster, and they keep running if you uninstall KubeNice.
- One KubeNice manages one cluster. It works with KubeBlocks 1.0.x, which it installs for you.
- The source code will be published in this repository when it is ready for others to work on. Until then you find the installer, the documentation and the issues here.

## Documentation

- [Installing KubeNice](docs/install.md): other ways to install, more servers, updating, uninstalling
- [Deploying an app from Git](docs/deploy-from-git.md)
- [Activity, users and databases inside PostgreSQL, MySQL and MariaDB](docs/database-users.md)
- [Terminals in apps and databases](docs/terminal.md)
- [Going back to a point in time](docs/point-in-time.md)
- [When a server dies](docs/node-failure.md)
- [Backing up KubeNice itself](docs/backup-restore.md)
- [All settings](docs/configuration.md)

## Questions and bugs

Open an [issue](https://github.com/kubenice/kubenice/issues). For a security problem, follow [SECURITY.md](SECURITY.md) instead of opening an issue.

KubeNice is licensed under [Apache-2.0](LICENSE).
