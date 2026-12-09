#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

CONF=/var/lib/kubelet/config.yaml
BAK=/root/cka-backup/xa-05

w2_ready() {
  [ "$(kubectl get node w2 -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}')" = "True" ]
}
w2_not_ready() {
  [ "$(kubectl get node w2 -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}')" != "True" ]
}

# 1. If an earlier run left w2 broken, repair it first (same steps as reset.sh).
on_node w2 "if [ -f $BAK/config.yaml ]; then cp -p $BAK/config.yaml $CONF; fi; rm -f /etc/kubernetes/pki/ca-root.crt; systemctl enable kubelet >/dev/null 2>&1; systemctl restart kubelet"
echo "Waiting for w2 to be Ready (up to 120s) ..."
wait_for 120 w2_ready || echo "WARNING: w2 did not become Ready before the setup"

fresh_ns xa-05

# 2. Move everything off w2 (add-ons such as metrics-server or CoreDNS included),
#    so that nothing the other exam tasks need is stranded on the broken node.
echo "Draining w2 ..."
kubectl drain w2 --ignore-daemonsets --delete-emptydir-data --force --timeout=150s >/dev/null 2>&1 \
  || echo "WARNING: drain of w2 did not finish cleanly"
kubectl -n kube-system rollout status deployment/coredns --timeout=120s >/dev/null 2>&1 || true
kubectl -n kube-system rollout status deployment/metrics-server --timeout=120s >/dev/null 2>&1 || true

# 3. Keep a backup of the original file (only once), then break the kubelet configuration.
on_node w2 "mkdir -p $BAK && { [ -f $BAK/config.yaml ] || cp -p $CONF $BAK/config.yaml; }"
on_node w2 "sed -i -E 's#^( *clientCAFile:).*#\\1 /etc/kubernetes/pki/ca-root.crt#' $CONF && systemctl restart kubelet"
on_node w2 "grep -q 'clientCAFile: /etc/kubernetes/pki/ca-root.crt' $CONF" \
  || { echo "ERROR: could not alter $CONF on w2" >&2; exit 1; }

echo "Waiting for w2 to go NotReady (up to 120s) ..."
wait_for 120 w2_not_ready || echo "WARNING: w2 is still Ready"
wait_for 30 bash -c 'kubectl get node w2 -o jsonpath="{.spec.taints[*].key}" | grep -Eq "unreachable|not-ready"' || true
kubectl uncordon w2 >/dev/null 2>&1 || true

# 4. A workload that can only run on w2.
cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: node-check
  namespace: xa-05
  labels:
    app: node-check
spec:
  replicas: 1
  selector:
    matchLabels:
      app: node-check
  template:
    metadata:
      labels:
        app: node-check
    spec:
      nodeSelector:
        kubernetes.io/hostname: w2
      containers:
        - name: pause
          image: registry.k8s.io/pause:3.10
EOF
