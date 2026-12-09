#!/usr/bin/env bash
# Installs the add-ons the practice tasks rely on. Run on cp1 once the three
# nodes have joined and Calico is up (see "Build the cluster" in the app):
#   sudo bash ~/lab/addons/install-addons.sh
# Versions were current on 2026-12-07. Safe to re-run.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run with sudo." >&2; exit 1; }
export KUBECONFIG=/etc/kubernetes/admin.conf

METRICS_SERVER=v0.9.1
LOCAL_PATH=v0.0.38
GATEWAY_API=v1.7.0
TRAEFIK_CHART=43.1.0
ETCD=v3.6.17

echo "== metrics-server $METRICS_SERVER"
kubectl apply -f "https://github.com/kubernetes-sigs/metrics-server/releases/download/$METRICS_SERVER/components.yaml"
# kubeadm kubelets use self-signed serving certificates, so metrics-server must skip verification.
if ! kubectl -n kube-system get deploy metrics-server -o jsonpath='{.spec.template.spec.containers[0].args}' | grep -q kubelet-insecure-tls; then
  kubectl -n kube-system patch deploy metrics-server --type=json \
    -p '[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
fi

echo "== local-path-provisioner $LOCAL_PATH"
kubectl apply -f "https://raw.githubusercontent.com/rancher/local-path-provisioner/$LOCAL_PATH/deploy/local-path-storage.yaml"

echo "== Helm"
if ! command -v helm >/dev/null; then
  curl -fsSL -o /tmp/get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-4
  bash /tmp/get_helm.sh
fi
helm version --short

echo "== Gateway API CRDs $GATEWAY_API"
kubectl apply --server-side -f "https://github.com/kubernetes-sigs/gateway-api/releases/download/$GATEWAY_API/standard-install.yaml"

echo "== Traefik (Ingress and Gateway API controller), chart $TRAEFIK_CHART"
helm repo add traefik https://traefik.github.io/charts >/dev/null 2>&1 || true
helm repo update traefik >/dev/null
helm upgrade --install traefik traefik/traefik --version "$TRAEFIK_CHART" \
  --namespace traefik --create-namespace \
  --set providers.kubernetesGateway.enabled=true \
  --set service.type=NodePort

echo "== etcdctl and etcdutl $ETCD"
if ! command -v etcdutl >/dev/null; then
  curl -fsSL -o /tmp/etcd.tgz "https://github.com/etcd-io/etcd/releases/download/$ETCD/etcd-$ETCD-linux-amd64.tar.gz"
  tar -xzf /tmp/etcd.tgz -C /tmp
  install -m 0755 "/tmp/etcd-$ETCD-linux-amd64/etcdctl" "/tmp/etcd-$ETCD-linux-amd64/etcdutl" /usr/local/bin/
  rm -rf /tmp/etcd.tgz "/tmp/etcd-$ETCD-linux-amd64"
fi
etcdctl version | head -1

echo
echo "Waiting for add-ons to become ready ..."
kubectl -n kube-system rollout status deploy/metrics-server --timeout=180s
kubectl -n local-path-storage rollout status deploy/local-path-provisioner --timeout=180s
kubectl -n traefik rollout status deploy/traefik --timeout=180s
echo
kubectl get storageclass,ingressclass,gatewayclass
echo
echo "Add-ons installed. Check with: kubectl top nodes (metrics take about a minute to appear)."
