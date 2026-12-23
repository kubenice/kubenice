#!/bin/sh
# Installs KubeNice with Helm. Run it again to update.
#
#   curl -fsSL https://raw.githubusercontent.com/kubenice/kubenice/main/install.sh | sudo sh
#
# On a Linux server without Kubernetes it first installs k3s and Longhorn. To install only KubeNice,
# into a cluster you already have, name its kubeconfig (sudo would drop the variable):
#
#   curl -fsSL https://raw.githubusercontent.com/kubenice/kubenice/main/install.sh | KUBECONFIG=<file> sh
#
#   KUBENICE_VERSION   version to install, such as 0.2.0 (default: the latest)
#   KUBENICE_PORT      port of the console on every node, 30000-32767 (default 30080, first install only)
#   KUBENICE_CHART     another chart reference or a .tgz file
set -eu

NAMESPACE=kubenice-system
LONGHORN_VERSION=1.7.2
SNAPSHOTTER=https://raw.githubusercontent.com/kubernetes-csi/external-snapshotter/v8.2.0

say() { printf '\n==> %s\n' "$*"; }
fail() { printf '\nStopped: %s\n' "$*" >&2; exit 1; }

# choose_cluster decides where KubeNice goes, and changes nothing yet.
choose_cluster() {
  if [ -n "${KUBECONFIG:-}" ]; then return; fi
  if [ -f "$K3S_CONFIG" ] && [ ! -f "$UNFINISHED" ]; then
    [ "$(id -u)" -eq 0 ] || fail "run this script as root: | sudo sh"
    export KUBECONFIG="$K3S_CONFIG"
    return
  fi
  [ "$(uname -s)" = Linux ] || fail "this is not a Linux server. $OTHER_CLUSTER"
  [ "$(id -u)" -eq 0 ] || fail "run this script as root: | sudo sh. $OTHER_CLUSTER"
  command -v systemctl >/dev/null 2>&1 || fail "this server does not use systemd, which k3s needs here."
  if [ ! -f "$UNFINISHED" ]; then
    command -v ss >/dev/null 2>&1 || fail "the command ss is missing. Install the package iproute2."
    # 6443 is the API server, 10250 the kubelet, which a worker runs too.
    if [ -d "$ROOT/etc/kubernetes" ] || ss -ltn | grep -Eq ':(6443|10250) '; then
      fail "this server already belongs to a Kubernetes cluster. $OTHER_CLUSTER"
    fi
  fi
  NEW_SERVER=1
}

check_helm() {
  command -v helm >/dev/null 2>&1 || return 0
  version="$(helm version --short)"
  version="${version#v}"
  major="${version%%.*}"
  minor="${version#*.}"
  minor="${minor%%.*}"
  if [ "$major" -lt 3 ] || { [ "$major" -eq 3 ] && [ "$minor" -lt 14 ]; }; then
    fail "Helm $version is too old. Install Helm 3.14 or later, then run this script again."
  fi
}

install_helm() {
  command -v helm >/dev/null 2>&1 && return
  say "Installing Helm"
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
  command -v helm >/dev/null 2>&1 || fail "Helm could not be installed. See https://helm.sh/docs/intro/install/"
}

# drop_unfinished RELEASE NAMESPACE removes the record of an install that was cut off, for example by
# a lost SSH session. Helm refuses to go on while it is there.
drop_unfinished() {
  kubectl delete secret --namespace "$2" -l "owner=helm,name=$1,status=pending-install" >/dev/null
}

# prepare_server turns an empty server into a cluster with replicated storage.
prepare_server() {
  mkdir -p "$ROOT/etc/kubenice"
  : >"$UNFINISHED"

  say "Installing the packages that storage needs"
  if command -v apt-get >/dev/null 2>&1; then
    export DEBIAN_FRONTEND=noninteractive
    apt-get update -qq
    apt-get install -y -qq open-iscsi nfs-common sudo curl ca-certificates bash openssl tar >/dev/null
  elif command -v dnf >/dev/null 2>&1; then
    dnf install -y -q iscsi-initiator-utils nfs-utils sudo curl ca-certificates bash openssl tar
  elif command -v yum >/dev/null 2>&1; then
    yum install -y -q iscsi-initiator-utils nfs-utils sudo curl ca-certificates bash openssl tar
  elif command -v zypper >/dev/null 2>&1; then
    zypper --non-interactive install open-iscsi nfs-client sudo curl ca-certificates bash openssl tar
  else
    fail "no apt, dnf, yum or zypper found on this server."
  fi
  modprobe iscsi_tcp 2>/dev/null || true
  systemctl enable --now iscsid 2>/dev/null || systemctl enable --now iscsi

  if [ ! -f "$K3S_CONFIG" ]; then
    say "Installing Kubernetes (k3s)"
    # Embedded etcd, so that more control-plane nodes can join later.
    curl -sfL https://get.k3s.io | sh -s - server --cluster-init
    [ -f "$K3S_CONFIG" ] || fail "k3s did not start. See: journalctl -u k3s"
  fi
  export KUBECONFIG="$K3S_CONFIG"
  tries=0
  until [ -n "$(kubectl get nodes -o name 2>/dev/null)" ]; do
    tries=$((tries + 1))
    [ "$tries" -lt 60 ] || fail "Kubernetes did not answer within two minutes. See: journalctl -u k3s"
    sleep 2
  done
  kubectl wait --for=condition=Ready node --all --timeout=180s >/dev/null

  install_helm

  say "Installing storage (Longhorn). This takes a few minutes"
  for crd in volumesnapshotclasses volumesnapshotcontents volumesnapshots; do
    kubectl apply -f "$SNAPSHOTTER/client/config/crd/snapshot.storage.k8s.io_$crd.yaml" >/dev/null
  done
  kubectl apply -n kube-system -f "$SNAPSHOTTER/deploy/kubernetes/snapshot-controller/rbac-snapshot-controller.yaml" >/dev/null
  kubectl apply -n kube-system -f "$SNAPSHOTTER/deploy/kubernetes/snapshot-controller/setup-snapshot-controller.yaml" >/dev/null
  helm repo add longhorn https://charts.longhorn.io --force-update >/dev/null
  drop_unfinished longhorn longhorn-system
  # The settings KubeNice uses when it installs Longhorn itself (internal/provision/longhorn.go).
  helm upgrade --install longhorn longhorn/longhorn --namespace longhorn-system --create-namespace \
    --version "$LONGHORN_VERSION" \
    --set defaultSettings.defaultReplicaCount=2 \
    --set defaultSettings.defaultDataLocality=best-effort \
    --set defaultSettings.nodeDownPodDeletionPolicy=delete-both-statefulset-and-deployment-pod \
    --set persistence.defaultClass=true \
    --set persistence.defaultClassReplicaCount=2 \
    --wait --timeout 15m >/dev/null
  kubectl apply -f - >/dev/null <<'EOF'
apiVersion: snapshot.storage.k8s.io/v1
kind: VolumeSnapshotClass
metadata:
  name: longhorn-snapshot-vsc
  annotations:
    snapshot.storage.kubernetes.io/is-default-class: "true"
driver: driver.longhorn.io
deletionPolicy: Delete
EOF
  # k3s marks its local disk as the default too; data belongs on Longhorn.
  kubectl annotate storageclass local-path storageclass.kubernetes.io/is-default-class=false --overwrite >/dev/null
}

check_storage() {
  classes="$(kubectl get storageclass -o jsonpath='{range .items[?(@.metadata.annotations.storageclass\.kubernetes\.io/is-default-class=="true")]}{.metadata.name}{"\n"}{end}')" ||
    fail "the cluster of $KUBECONFIG does not answer."
  [ -n "$classes" ] || fail "the cluster has no default storage class, so KubeNice has nowhere to keep its data."
}

install_kubenice() {
  # The chart puts roles into the namespace of KubeBlocks, which is installed later from the console.
  kubectl get namespace kb-system >/dev/null 2>&1 || kubectl create namespace kb-system >/dev/null
  set -- upgrade --install kubenice "${KUBENICE_CHART:-oci://ghcr.io/kubenice/charts/kubenice}" \
    --namespace "$NAMESPACE" --create-namespace --atomic --timeout 10m
  if [ "$FIRST" -eq 1 ]; then
    say "Installing KubeNice"
    set -- "$@" --set service.type=NodePort --set "service.nodePort=${KUBENICE_PORT:-30080}" \
      --set metrics.bundled.enabled=true --set logs.bundled.enabled=true
  else
    say "Updating KubeNice"
    set -- "$@" --reset-then-reuse-values
  fi
  if [ -n "${KUBENICE_VERSION:-}" ]; then set -- "$@" --version "${KUBENICE_VERSION#v}"; fi
  helm "$@" >/dev/null
}

# connect_server lets KubeNice reach this server over SSH, which it needs to install KubeBlocks and
# to add nodes. It runs the command that the console shows under "Prepare target host".
connect_server() {
  api="http://127.0.0.1:$1/api/v1"
  jar="$(mktemp)"
  if printf '{"username":"admin","password":"%s"}' "$2" |
    curl -fsS -c "$jar" -H 'Content-Type: application/json' --data @- "$api/auth/sign-in" >/dev/null &&
    key="$(curl -fsS -b "$jar" "$api/platform/setup/ssh-key")" &&
    # kubectl reads the JSON, so that the server needs no other tool for it.
    command="$(printf '{"apiVersion":"v1","kind":"ConfigMap","metadata":{"name":"key"},"data":%s}' "$key" |
      kubectl create --dry-run=client -f - -o jsonpath='{.data.command}')" &&
    sh -c "$command" &&
    curl -fsS -b "$jar" -H 'Content-Type: application/json' -X POST "$api/platform/readiness/scans" >/dev/null; then
    connected=0
  else
    connected=1
  fi
  rm -f "$jar"
  return "$connected"
}

address() {
  for type in ExternalIP InternalIP; do
    ip="$(kubectl get nodes -o jsonpath="{.items[0].status.addresses[?(@.type==\"$type\")].address}")"
    if [ -n "$ip" ]; then
      echo "${ip%% *}"
      return
    fi
  done
}

main() {
  ROOT="${KUBENICE_INSTALL_ROOT:-}" # tests only
  K3S_CONFIG="$ROOT/etc/rancher/k3s/k3s.yaml"
  UNFINISHED="$ROOT/etc/kubenice/installing"
  OTHER_CLUSTER="To install into a cluster you have, use: | KUBECONFIG=<file> sh"
  NEW_SERVER=0
  FIRST=1
  export PATH="$PATH:/usr/local/bin"

  choose_cluster
  check_helm
  if [ "$NEW_SERVER" -eq 1 ]; then
    trap '[ $? -eq 0 ] || printf "\nThe installation is not finished. Run the same command again to continue.\n" >&2' EXIT
    prepare_server
  else
    command -v kubectl >/dev/null 2>&1 || fail "kubectl is missing. See https://kubernetes.io/docs/tasks/tools/"
    check_storage
    install_helm
  fi
  drop_unfinished kubenice "$NAMESPACE"
  case "$(helm status kubenice --namespace "$NAMESPACE" 2>/dev/null)" in
    *"STATUS: pending"*) fail "an update of KubeNice is running, or was cut off. If none is running, run this and try again:
  helm rollback kubenice --namespace $NAMESPACE" ;;
    *STATUS:*) FIRST=0 ;;
  esac
  install_kubenice

  port="$(kubectl get service kubenice --namespace "$NAMESPACE" -o jsonpath='{.spec.ports[0].nodePort}')"
  echo
  if [ "$FIRST" -eq 0 ] && [ "$NEW_SERVER" -eq 0 ]; then
    echo "KubeNice is up to date.${port:+ Open http://$(address):$port}"
    return
  fi
  password="$(kubectl get secret kubenice-admin --namespace "$NAMESPACE" -o jsonpath='{.data.password}' | base64 -d)"
  hint=""
  if [ "$NEW_SERVER" -eq 1 ] && ! connect_server "$port" "$password"; then
    hint='
The dialog shows a command under "Prepare target host". Run it on this server first.'
  fi
  cat <<EOF
KubeNice is ready.

  Open       http://$(address):$port
  User       admin
  Password   $password

Next: sign in, open Platform > Nodes, choose "Initialize KubeBlocks" and pick your database engines.$hint
EOF
  if [ "$NEW_SERVER" -eq 1 ]; then rm -f "$UNFINISHED"; fi
}

main
