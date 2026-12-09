#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=arch-lifecycle-02
DIR=/opt/cka/arch-lifecycle-02
B=/root/cka-backup/arch-lifecycle-02
M=/etc/kubernetes/manifests/etcd.yaml

# If an earlier attempt left etcd on another data directory, go back to the original first.
if ! grep -Eq '^[[:space:]]*path: /var/lib/etcd[[:space:]]*$' "$M"; then
  if [ -f "$B/etcd.yaml" ]; then
    echo "etcd is not on /var/lib/etcd. Restoring the original manifest first (about a minute) ..."
    cp "$B/etcd.yaml" "$M"
    systemctl restart kubelet
    sleep 40
  else
    echo "etcd does not use /var/lib/etcd and there is no manifest backup." >&2
    echo "Roll cp1 back to a Proxmox snapshot before running this task." >&2
    exit 1
  fi
fi

if ! wait_for 240 kubectl get --raw /readyz; then
  echo "The API server is not answering. Roll cp1 back to a Proxmox snapshot." >&2
  exit 1
fi

# Keep the known-good manifest for reset.sh (outside the manifests directory).
mkdir -p "$B"
cp -p "$M" "$B/etcd.yaml"

rm -rf /var/lib/etcd-restore
rm -rf "$DIR"
mkdir -p "$DIR"

# State that the backup will contain.
fresh_ns "$NS"
kubectl -n "$NS" create configmap release-notes --from-literal=version=stable >/dev/null

if ! ETCDCTL_API=3 etcdctl --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  snapshot save "$DIR/etcd-backup.db" >/dev/null 2>&1; then
  echo "Could not take the etcd snapshot." >&2
  exit 1
fi
chmod 644 "$DIR/etcd-backup.db"
chown -R "$LAB_USER": "$DIR"

# Changes made after the backup. The restore must undo both.
kubectl -n "$NS" patch configmap release-notes --type merge -p '{"data":{"version":"broken"}}' >/dev/null
kubectl -n "$NS" create configmap mistake --from-literal=note=created-after-the-backup >/dev/null

echo "The backup is at $DIR/etcd-backup.db"
echo "Take a Proxmox snapshot of cp1 now, before you start."
