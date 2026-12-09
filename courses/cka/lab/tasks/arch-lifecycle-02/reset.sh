#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=arch-lifecycle-02
B=/root/cka-backup/arch-lifecycle-02
M=/etc/kubernetes/manifests/etcd.yaml

# Put etcd back on its original data directory /var/lib/etcd, which the task never touched.
if ! grep -Eq '^[[:space:]]*path: /var/lib/etcd[[:space:]]*$' "$M"; then
  if [ -f "$B/etcd.yaml" ]; then
    echo "Restoring the original etcd manifest (about a minute) ..."
    cp "$B/etcd.yaml" "$M"
    systemctl restart kubelet
    sleep 40
  else
    echo "No manifest backup found. Roll cp1 back to the Proxmox snapshot instead." >&2
    exit 1
  fi
fi

if ! wait_for 240 kubectl get --raw /readyz; then
  echo "The API server did not come back. Roll cp1 back to the Proxmox snapshot." >&2
  exit 1
fi

kubectl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null
rm -rf /var/lib/etcd-restore /opt/cka/arch-lifecycle-02 "$B"
echo "etcd is back on /var/lib/etcd. If anything still looks wrong, roll cp1 back to the Proxmox snapshot."
