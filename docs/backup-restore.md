# Backing up and restoring KubeNice

English · [Tiếng Việt](vi/backup-restore.md)

This page is about KubeNice's own data. Backups of your databases are separate: they go to the backup repositories you configure in the console.

## What KubeNice does by itself

KubeNice writes a copy of its data store every 24 hours and keeps the 7 newest in `backups/` inside its data directory `/data`. It keeps fewer when the volume is short of space. A copy is one SQLite file named after its UTC time, such as `kubenice-20261222T100509Z.db`.

**Platform → Setup & updates → KubeNice data copies** lists the copies. **Copy now** makes one right away, for example before a risky change, and **Download** saves one to your computer. Both need the permission `platform:manage` and are recorded in the audit log.

The copies are on the same volume as the data they protect. They help when the data store is damaged or someone made a mistake. If the volume itself is lost, only a copy you downloaded helps, so download one regularly and keep it somewhere else.

A copy holds:

- accounts, password hashes, roles and projects
- settings, alert rules and maintenance windows
- the audit log
- stored credentials (SSH keys, kubeconfigs, join tokens, application credentials), encrypted

A copy does not hold:

- the encryption key
- the secrets of notification channels, which are in the Kubernetes Secret `<release>-notification-channels`
- your databases, their backups, or anything else that lives in the cluster

Treat a copy like a password file: anyone who has it can read the accounts and the audit log.

## Save the encryption key

**Without the encryption key, the stored credentials in a copy cannot be read.** No copy and no download contains the key. Save it once, in a password manager or another safe place, away from the copies.

The commands on this page use these variables. Change them if your release or namespace has another name:

```sh
NS=kubenice-system
RELEASE=kubenice
DEPLOY=kubenice
PVC=kubenice
```

`DEPLOY` and `PVC` are the same as the release name when that name contains `kubenice`; otherwise both are `<release>-kubenice`. With `persistence.existingClaim`, `PVC` is the name of that claim.

See which key your install uses:

```sh
kubectl get deployment --namespace "$NS" "$DEPLOY" \
  -o jsonpath='{.spec.template.spec.containers[0].env[?(@.name=="KUBENICE_SECRET_KEY")].valueFrom.secretKeyRef.name}'; echo
```

If this prints a name, the key is in that Secret (the value `secretKey.existingSecret`). Save it to a file:

```sh
kubectl get secret --namespace "$NS" <printed-name> -o jsonpath='{.data.secretKey}' | base64 -d > kubenice-master.key
```

If it prints an empty line, no key was configured. KubeNice then generated one on its first start and keeps it in `/data/master.key`, on the data volume. The KubeNice image has no shell, so read the file through a helper pod on the same node:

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

In both cases, check that `kubenice-master.key` is not empty, then move it to your safe place.

## Before you restore

- You need the copy, the encryption key and the KubeNice version that made the copy. Start that same version on the copy, and update afterwards. An older version refuses a data store written by a newer one.
- Restoring replaces everything in KubeNice with the state of that moment. Later accounts, settings and audit entries are gone, and people sign in with the password they had then.
- Databases and applications in the cluster are not touched.
- If KubeNice's SSH key was changed after the copy was made, the nodes no longer accept the restored one. Run the **Prepare target host** command on them again.

## Restore

Run these commands on a computer with `kubectl` and `helm`, in the directory that holds the copy and, if you need it, `kubenice-master.key`. Set the four variables from [Save the encryption key](#save-the-encryption-key), and the file name of your copy:

```sh
COPY=kubenice-20261222T100509Z.db
```

### 1. Install the same version, if the volume or the release is gone

Skip this step when KubeNice is still installed and its volume still exists.

If your install kept the key in a Secret and that Secret is gone, create it first, under the name in `secretKey.existingSecret`:

```sh
kubectl create namespace "$NS" --dry-run=client -o yaml | kubectl apply -f -
kubectl create secret generic --namespace "$NS" <secret-name> --from-file=secretKey=kubenice-master.key
```

If the release is gone, install that version again, the same way as the first time. With the script:

```sh
curl -fsSL https://raw.githubusercontent.com/kubenice/kubenice/main/install.sh | sudo KUBENICE_VERSION=<version> sh
```

If you had settings of your own, such as `secretKey.existingSecret`, install [with Helm](install.md#with-helm) instead and pass them again with `--version <version>`.

If the release is still there (`helm list --namespace "$NS"`) and only the volume claim is gone, let Helm create the claim again:

```sh
helm upgrade "$RELEASE" oci://ghcr.io/kubenice/charts/kubenice \
  --namespace "$NS" --version <version> --reset-then-reuse-values
```

The new instance starts with an empty data store. The next steps replace it.

### 2. Stop KubeNice

```sh
kubectl scale deployment --namespace "$NS" "$DEPLOY" --replicas=0
kubectl wait --namespace "$NS" --for=delete pod \
  -l "app.kubernetes.io/name=kubenice,app.kubernetes.io/instance=$RELEASE" --timeout=2m
```

### 3. Open the volume in a helper pod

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

If you did not download a copy and the volume still has some, list them, set `COPY` to the one you want and fetch it:

```sh
kubectl exec --namespace "$NS" kubenice-restore -- ls -l /data/backups
kubectl exec --namespace "$NS" kubenice-restore -- cat "/data/backups/$COPY" > "$COPY"
```

### 4. Send the copy to the volume

```sh
kubectl cp "$COPY" "$NS/kubenice-restore:/data/restore.db"
```

Do not send it with `kubectl exec -i ... < file` instead: that can cut the file short without an error.

If the volume is full, delete copies you do not need and send it again:

```sh
kubectl exec --namespace "$NS" kubenice-restore -- rm /data/restore.db /data/backups/<old-copy>.db
```

### 5. Put the copy in place

This first compares the file on the volume with yours and stops when they differ; then nothing has changed, and you can repeat step 4. Otherwise it moves the current data store, with its `-wal` and `-shm` files, into a directory `before-restore-<time>` on the volume and puts the copy where it was. It also moves away the marker of an unfinished update, which could otherwise replace the restored data at the next start.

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

### 6. Put the key file in place

Skip this step when the key is in a Secret (`secretKey.existingSecret`), or when you restore onto the volume the copy came from: its key file is still there.

```sh
kubectl cp kubenice-master.key "$NS/kubenice-restore:/data/master.key"
kubectl exec --namespace "$NS" kubenice-restore -- chmod 600 /data/master.key
```

### 7. Start KubeNice

```sh
kubectl delete pod --namespace "$NS" kubenice-restore
kubectl scale deployment --namespace "$NS" "$DEPLOY" --replicas=1
kubectl rollout status deployment --namespace "$NS" "$DEPLOY" --timeout=5m
```

Continue with [Check the result](#check-the-result).

## Check the result

1. Sign in with an account and password from the time of the copy. The admin password that a new install generated does not apply: the accounts come from the copy.
2. Open **Platform → Setup & updates → SSH access**. When KubeNice can sign in to the nodes, the stored credentials work and the key is the right one.
3. If KubeNice does not start and its log says `decrypt stored cluster`, or credentials do not work, it is running with another key. Put the right key in place and restart it.
4. On a new cluster, enter the secrets of your notification channels again.

When everything works, delete the `before-restore-<time>` directory. It takes up space on the data volume, and it holds the earlier accounts and key. Stop KubeNice and open the volume again (steps 2 and 3), then delete the directory and start KubeNice (step 7):

```sh
kubectl exec --namespace "$NS" kubenice-restore -- sh -c 'rm -r /data/before-restore-*'
```
