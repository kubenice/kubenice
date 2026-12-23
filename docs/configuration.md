# Configuration

English · [Tiếng Việt](vi/configuration.md)

The KubeNice server reads its settings from command-line flags and environment variables. A flag beats the environment variable, which beats the default. The environment variable for a flag is `KUBENICE_` plus the flag name in upper case with dashes turned into underscores, so `--listen-address` becomes `KUBENICE_LISTEN_ADDRESS`. An empty environment variable counts as unset.

The server checks every value at start-up. If one is invalid, it prints the flag, the environment variable and the reason to stderr and exits with status 2.

`kubenice --version` prints the version and exits.

## Settings

| Flag | Environment variable | Default | Meaning |
| --- | --- | --- | --- |
| `--listen-address` | `KUBENICE_LISTEN_ADDRESS` | `:8080` | Address the server listens on. |
| `--data-dir` | `KUBENICE_DATA_DIR` | `./data` | Directory for the SQLite database. The container image sets `/data`. |
| `--kubeconfig` | `KUBENICE_KUBECONFIG` | empty | Path to a kubeconfig file. When empty, the `KUBECONFIG` environment variable is used. |
| `--kube-context` | `KUBENICE_KUBE_CONTEXT` | empty | Context to use in the kubeconfig. Needs a kubeconfig path. |
| `--project-cluster-role` | `KUBENICE_PROJECT_CLUSTER_ROLE` | empty | ClusterRole that KubeNice binds in each project namespace so it can read Secrets there. The Helm chart sets it. Empty, or with a kubeconfig path, KubeNice creates no RoleBindings. |
| `--kubeblocks-namespace` | `KUBENICE_KUBEBLOCKS_NAMESPACE` | `kb-system` | Namespace where KubeBlocks runs; backup repository credentials are stored there. |
| `--tls-cert-file` | `KUBENICE_TLS_CERT_FILE` | empty | TLS certificate file. Set together with `--tls-key-file`. |
| `--tls-key-file` | `KUBENICE_TLS_KEY_FILE` | empty | TLS private key file. Set together with `--tls-cert-file`. |
| `--log-level` | `KUBENICE_LOG_LEVEL` | `info` | `debug`, `info`, `warn` or `error`. |
| `--log-format` | `KUBENICE_LOG_FORMAT` | `json` | `json` or `text`. |
| `--cookie-secure` | `KUBENICE_COOKIE_SECURE` | `auto` | Whether the session cookie carries the Secure attribute: `auto`, `true` or `false`. |
| `--trusted-proxies` | `KUBENICE_TRUSTED_PROXIES` | empty | Comma-separated CIDRs of reverse proxies to trust, such as `10.0.0.0/8`. |
| `--session-idle-timeout` | `KUBENICE_SESSION_IDLE_TIMEOUT` | `2h` | Time without activity after which a session ends. |
| `--session-max-lifetime` | `KUBENICE_SESSION_MAX_LIFETIME` | `12h` | Longest a session can last. |
| `--audit-retention-days` | `KUBENICE_AUDIT_RETENTION_DAYS` | `90` | Days to keep audit events. `0` keeps them forever. |
| `--shutdown-timeout` | `KUBENICE_SHUTDOWN_TIMEOUT` | `15s` | Time allowed for in-flight requests when the server stops. |
| `--admin-password` | `KUBENICE_ADMIN_PASSWORD` | empty | Initial password of the `admin` account. |
| `--secret-key` | `KUBENICE_SECRET_KEY` | empty | 32-byte AES-256 key (64 hex characters or base64) encrypting stored SSH keys, kubeconfigs and cluster join tokens. When empty, KubeNice generates and loads `<data-dir>/master.key` (`0600`). |
| `--terminal` | `KUBENICE_TERMINAL` | `false` | `true` or `false`. Lets people an administrator chooses open a shell in the containers of apps and databases. With the Helm chart, set `terminal.enabled=true`, which also grants `pods/exec` in project namespaces. |
| `--metrics-url` | `KUBENICE_METRICS_URL` | empty | Prometheus-compatible query API URL. When empty, KubeNice uses the store installed by **Enable monitoring** in the console, if there is one. |
| `--metrics-bearer-token-file` | `KUBENICE_METRICS_BEARER_TOKEN_FILE` | empty | File holding the bearer token for the metrics source. |
| `--metrics-ca-file` | `KUBENICE_METRICS_CA_FILE` | empty | CA bundle that signs the metrics source's TLS certificate. |
| `--logs-url` | `KUBENICE_LOGS_URL` | empty | VictoriaLogs query API URL; empty means no historical log store. |
| `--logs-bearer-token-file` | `KUBENICE_LOGS_BEARER_TOKEN_FILE` | empty | File holding the bearer token for the log store. |
| `--logs-ca-file` | `KUBENICE_LOGS_CA_FILE` | empty | CA bundle that signs the log store's TLS certificate. |
| `--metrics-listen-address` | `KUBENICE_METRICS_LISTEN_ADDRESS` | `:9090` | Address serving KubeNice's own `/metrics`; passing `--metrics-listen-address=""` disables it. |
| `--alert-evaluation-interval` | `KUBENICE_ALERT_EVALUATION_INTERVAL` | `1m` | How often alert rules are evaluated, at least `15s`. |
| `--alert-repeat-interval` | `KUBENICE_ALERT_REPEAT_INTERVAL` | `4h` | How often a firing, unacknowledged alert is notified again, at least `15m`. |
| `--alert-retention-days` | `KUBENICE_ALERT_RETENTION_DAYS` | `90` | Days to keep resolved alerts and deliveries. `0` keeps them forever. |
| `--notification-secret` | `KUBENICE_NOTIFICATION_SECRET` | empty | `<namespace>/<name>` of the Kubernetes Secret holding notification channel secrets. |
| `--external-url` | `KUBENICE_EXTERNAL_URL` | empty | Public URL of the console, used in notification links. |
| `--maintenance-default-window` | `KUBENICE_MAINTENANCE_DEFAULT_WINDOW` | empty | Weekly UTC maintenance window for databases without their own, formatted `ddd:hh:mm-ddd:hh:mm` such as `Sun:18:00-Sun:19:00`; empty means none. |
| `--exposure-port-range` | `KUBENICE_EXPOSURE_PORT_RANGE` | `30000-32767` | External port range (`first-last`) assigned to exposed database services; must lie inside the Kubernetes API server's `--service-node-port-range`. |
| `--update-check` | `KUBENICE_UPDATE_CHECK` | `true` | `true` or `false`. Whether KubeNice looks for newer releases. |
| `--update-chart` | `KUBENICE_UPDATE_CHART` | `oci://ghcr.io/kubenice/charts/kubenice` | OCI reference of the KubeNice Helm chart. Must start with `oci://`. |
| `--update-image` | `KUBENICE_UPDATE_IMAGE` | `ghcr.io/kubenice/kubenice` | Container image repository whose tags are the KubeNice releases. |

Durations use Go syntax, such as `30m` or `2h`, and must be greater than 0. The idle timeout must not exceed the maximum lifetime.

## Notes

### Kubernetes access

With a kubeconfig path (from the flag, `KUBENICE_KUBECONFIG` or `KUBECONFIG`), the server uses that file and the context from `--kube-context`, or the file's current context. With no path, it uses the in-cluster service account when running in a pod, or the active managed cluster stored in SQLite. With none of these available, the server starts in unconfigured mode so an administrator can sign in and bootstrap a `k3s` cluster over SSH or connect a `kubeconfig` from Platform > Nodes. Setting `--kube-context` without a kubeconfig path is an error.

In the cluster, KubeNice has no cluster-wide access to Secrets. When `--project-cluster-role` is set, it creates RoleBinding `kubenice-project` to that ClusterRole in a project's namespace when the project is created or adopted, deletes it when the project is deleted, and recreates any missing ones at start-up. With a kubeconfig path it acts as the kubeconfig user and skips the RoleBindings. That user needs `create` on `pods/portforward` in the project namespaces for KubeNice to show the sessions of databases and manage the users inside them, and `create` on `pods/exec` there for [terminals](terminal.md).

### Admin password

The `admin` account is created on first start, only when the database holds no accounts. After that the setting is ignored. If you leave it empty, the server generates a password, writes it once to the log at WARN level and requires a change at first sign-in. A password you set must pass the password policy, or the server exits.

The password is hidden in the configuration the server logs at start-up.

### TLS and cookies

Without `--tls-cert-file` and `--tls-key-file` the server speaks plain HTTP. Set both to serve HTTPS. With `--cookie-secure=auto`, the cookie's Secure attribute follows how the request arrived. Set `false` when you serve the console over plain HTTP, as the Compose example does, or `true` when TLS ends at a proxy in front.

### Trusted proxies

Behind a reverse proxy, list the proxy's address range in `--trusted-proxies` so the server can tell it apart from direct clients.

### Live updates through a proxy

The console keeps one long-lived request open to `GET /api/v1/changes`, a server-sent events stream that says which databases changed. A proxy in front of KubeNice must pass it through unbuffered and allow it to sit idle for at least 25 seconds, the interval of the server's heartbeat. The server sends `X-Accel-Buffering: no`, which nginx honours. With the ingress-nginx controller you can also set the annotation `nginx.ingress.kubernetes.io/proxy-buffering: "off"`. When the stream cannot connect, the console falls back to polling and its header says live updates are paused.

### Logs and audit events

Application logs go to stderr in the chosen format. Audit events are always written to stdout as JSON lines, whatever `--log-format` says, and are also stored in the database until the retention period ends.

### Health endpoints

`GET /healthz` returns 200 when the process is up. `GET /readyz` returns 503 when the data store is not ready. Until the process has been ready once, it also returns 503 while a configured cluster's Kubernetes API or the KubeBlocks caches are not ready; after that a cluster outage is only reported in the response, so that the console stays reachable. While no cluster is configured yet, `kubernetes` is reported as `unconfigured` without failing `/readyz`. A missing KubeBlocks install is also reported in the response without failing it.

## Helm chart

The chart sets these environment variables from its values:

| Value | Sets |
| --- | --- |
| `kubeblocks.namespace` | `KUBENICE_KUBEBLOCKS_NAMESPACE` |
| `config.logLevel` | `KUBENICE_LOG_LEVEL` |
| `config.logFormat` | `KUBENICE_LOG_FORMAT` |
| `config.cookieSecure` | `KUBENICE_COOKIE_SECURE`; with `auto`, the chart sets `true` when the ingress is enabled and has `tls`, because the pod sees plain HTTP behind it |
| `config.trustedProxies` | `KUBENICE_TRUSTED_PROXIES` |
| `config.exposurePortRange` | `KUBENICE_EXPOSURE_PORT_RANGE` |
| `config.metricsUrl`, `metrics.bundled.enabled` | `KUBENICE_METRICS_URL`; when `config.metricsUrl` is empty and `metrics.bundled.enabled` is `true`, the chart points to the bundled VictoriaMetrics service |
| `config.logsUrl`, `logs.bundled.enabled` | `KUBENICE_LOGS_URL`; when `config.logsUrl` is empty and `logs.bundled.enabled` is `true`, the chart points to the bundled VictoriaLogs service |
| `config.externalUrl`, `ingress.hosts` | `KUBENICE_EXTERNAL_URL`; when `config.externalUrl` is empty and the ingress is enabled, the chart uses the first ingress host |
| `config.alertEvaluationInterval` | `KUBENICE_ALERT_EVALUATION_INTERVAL` |
| `config.alertRepeatInterval` | `KUBENICE_ALERT_REPEAT_INTERVAL` |
| `config.alertRetentionDays` | `KUBENICE_ALERT_RETENTION_DAYS` |
| `admin.password`, `admin.existingSecret` | `KUBENICE_ADMIN_PASSWORD`, read from a Secret |

The chart also sets `KUBENICE_DATA_DIR`, `KUBENICE_LISTEN_ADDRESS`, `KUBENICE_PROJECT_CLUSTER_ROLE` and `KUBENICE_NOTIFICATION_SECRET`. For any other setting, add an entry to `extraEnv`:

```yaml
extraEnv:
  - name: KUBENICE_AUDIT_RETENTION_DAYS
    value: "30"
```

## Docker Compose

The example in `deploy/compose/compose.yaml` sets `KUBENICE_KUBECONFIG`, `KUBENICE_DATA_DIR`, `KUBENICE_ADMIN_PASSWORD` and `KUBENICE_COOKIE_SECURE`. Add any other variable under `environment`.
