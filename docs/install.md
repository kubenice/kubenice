# Installing KubeNice

English · [Tiếng Việt](vi/install.md)

## With the script

```sh
curl -fsSL https://raw.githubusercontent.com/kubenice/kubenice/main/install.sh | sudo sh
```

The server needs systemd, one of apt, dnf, yum or zypper, and internet access. Your browser must reach it on port 30080. The script prints the address that the server has on its own network; from outside, use its public address.

On our test server, with 8 GB of memory, 2.5 GB was in use after the installation and 3.5 GB once KubeBlocks was there. Your databases need memory on top of that.

On a server without Kubernetes the script installs:

- [k3s](https://k3s.io), a small Kubernetes, with embedded etcd so that more servers can join
- [Longhorn](https://longhorn.io), which keeps a copy of each volume on a second server
- KubeNice, with its stores for metrics (15 days) and database logs (7 days)

It also creates the user `kubenice` with passwordless sudo and KubeNice's SSH key. KubeNice signs in with it to install KubeBlocks, add servers and check them for security updates.

If the script stops halfway, run it again. It continues where it stopped.

These settings go in front of `sh`:

| Setting | Meaning |
| --- | --- |
| `KUBECONFIG` | Install into the cluster of this kubeconfig file. Only KubeNice is installed there. Use `sh` without `sudo`, which drops the variable. |
| `KUBENICE_VERSION` | A version such as `0.2.0`. Without it you get the latest. |
| `KUBENICE_PORT` | The port of the console, from 30000 to 32767. Only the first install reads it. |
| `KUBENICE_CHART` | Another place for the Helm chart, such as your own registry or a `.tgz` file. |

For example:

```sh
curl -fsSL https://raw.githubusercontent.com/kubenice/kubenice/main/install.sh | sudo KUBENICE_PORT=30090 sh
```

### Into a cluster you have

`KUBECONFIG` must belong to a cluster administrator, and `kubectl` must be installed. If Helm is missing, the script installs it on your computer. The cluster needs a default storage class, where KubeNice keeps its data. A server that already runs k3s does not need `KUBECONFIG`.

## First steps in the console

1. Open **Platform → Setup & updates**, choose **Initialize KubeBlocks** and pick your engines. Valkey, MariaDB, RustFS, NATS, Memcached and Typesense come later, from the **Engines** page. If the dialog asks for a server, run the command under **Prepare target host** on one of your control-plane servers and enter its address.
2. Create a project, then a database in it.
3. Before production, open **Platform → Setup & updates → Readiness**. It lists what is missing, with a fix you can start from the page where there is one.

## Add a server

1. Open **Platform → Nodes → Add node**.
2. Run the command under **Prepare target host** on the new server, as root.
3. Enter its address, choose a role and leave **Prepare Linux OS packages** on.

**Worker** runs databases and apps. **Control plane (HA)** also runs Kubernetes itself, and **Voting only (etcd)** only helps the others agree. With three servers in the last two roles, the cluster survives the loss of one.

As long as you have one server, Longhorn reports volumes as degraded, because there is no second server for the copy. They work. The copy is made when a second server joins.

## With Helm

The script runs these steps too. On a cluster that you manage yourself:

```sh
kubectl create namespace kb-system
helm install kubenice oci://ghcr.io/kubenice/charts/kubenice \
  --namespace kubenice-system --create-namespace \
  --set service.type=NodePort --set service.nodePort=30080 \
  --set metrics.bundled.enabled=true --set logs.bundled.enabled=true \
  --wait --timeout 10m
kubectl get secret --namespace kubenice-system kubenice-admin -o jsonpath='{.data.password}' | base64 -d; echo
```

KubeBlocks will live in `kb-system`. The chart puts roles there, so the namespace must exist first. The last command prints the password of `admin`.

Chart and image are public. To see every option:

```sh
helm show values oci://ghcr.io/kubenice/charts/kubenice
```

## Reach the console another way

**With a domain name.** If your cluster has an ingress controller, as k3s does, keep the current values and add the host:

```sh
helm upgrade kubenice oci://ghcr.io/kubenice/charts/kubenice \
  --namespace kubenice-system --reset-then-reuse-values \
  --set ingress.enabled=true --set 'ingress.hosts[0].host=kubenice.example.com' \
  --set 'ingress.hosts[0].paths[0].path=/' --set 'ingress.hosts[0].paths[0].pathType=Prefix'
```

**On a port such as 8080.** Ports outside 30000 to 32767 need a Service of your own. On k3s this one opens port 8080 on every server, and updates leave it alone:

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

**Without opening a port.** Forward it to your computer, then open <http://localhost:8080>:

```sh
kubectl port-forward --namespace kubenice-system svc/kubenice 8080:8080
```

## Update

**Platform → Setup & updates → Updates** shows the installed and the latest version. KubeNice looks for a new one every 6 hours. **Update to** makes a copy of KubeNice's data and then runs Helm. The console is away for about a minute. If the new version does not start, Helm goes back to the old one and the page says so.

Running the install script again does the same without the copy. So does Helm:

```sh
helm upgrade kubenice oci://ghcr.io/kubenice/charts/kubenice \
  --namespace kubenice-system --reset-then-reuse-values --atomic
```

Do not leave out `--reset-then-reuse-values`, which needs Helm 3.14 or later. Without it your settings fall back to the defaults, and those can include the storage class, the port and the encryption key. Going back to an older version is not supported.

The update button and the switch for [terminals](terminal.md) use the ServiceAccount `kubenice-updater`, which has the rights of a cluster administrator. Someone who takes over KubeNice could use them. To remove it, set `selfUpdate.enabled=false`; the console then shows the command to run yourself. To stop looking for new versions as well, set `KUBENICE_UPDATE_CHECK=false` ([all settings](configuration.md)).

## KubeNice's SSH key

The private key exists only in KubeNice's data. **Platform → Setup & updates → SSH access** shows whether KubeNice can sign in to each server, and **Change key** replaces the key on all of them.

If you install KubeNice again without its old data, it has a new key. Run the command under **Prepare target host** on every server, and delete the old key from `~kubenice/.ssh/authorized_keys`. Until then you see `ssh: unable to authenticate`.

## Uninstall

```sh
helm uninstall kubenice --namespace kubenice-system
```

This deletes KubeNice's own data: accounts, audit log, stored credentials and the SSH key. [Save a copy](backup-restore.md) first if you may come back. Your databases, KubeBlocks and Longhorn stay and keep running.

## Look around with Docker

You can open the console without a cluster:

```sh
docker run -d --name kubenice -p 8080:8080 \
  -e KUBENICE_COOKIE_SECURE=false \
  -v kubenice-data:/data \
  ghcr.io/kubenice/kubenice:<version>
docker logs kubenice
```

Open <http://localhost:8080> and sign in as `admin` with the password from the log. You have to change it the first time. From there you can connect a cluster, or let KubeNice create one on a server that you reach over SSH.
