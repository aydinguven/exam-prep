#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# No namespaced work in this task. Start from a clean state.
kubectl delete storageclass stor-sc-01-fast stor-sc-01-legacy --ignore-not-found >/dev/null 2>&1 || true

cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: stor-sc-01-legacy
  annotations:
    storageclass.kubernetes.io/is-default-class: "true"
provisioner: kubernetes.io/no-provisioner
reclaimPolicy: Delete
volumeBindingMode: WaitForFirstConsumer
EOF
wait_for 20 kubectl get storageclass stor-sc-01-legacy
