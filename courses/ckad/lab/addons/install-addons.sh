#!/usr/bin/env bash
# Installs the add-ons the CKAD practice tasks rely on. Run on cp1 once the three nodes are
# Ready (see "Cluster and add-ons" in the app):
#   sudo bash ~/ckad-lab/addons/install-addons.sh
# Versions were current on 2026-12-07. Safe to re-run.
#
# Anything that is already there is left exactly as it is. On a cluster shared with CKA Trainer
# this only adds what is missing (normally just podman and jq) and changes nothing CKA uses.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run with sudo." >&2; exit 1; }
export KUBECONFIG=/etc/kubernetes/admin.conf

METRICS_SERVER=v0.9.1
LOCAL_PATH=v0.0.38
TRAEFIK_CHART=43.1.0

echo "== metrics-server $METRICS_SERVER"
if kubectl -n kube-system get deploy metrics-server >/dev/null 2>&1; then
  echo "already installed, leaving it alone"
else
  kubectl apply -f "https://github.com/kubernetes-sigs/metrics-server/releases/download/$METRICS_SERVER/components.yaml"
  # kubeadm kubelets use self-signed serving certificates, so metrics-server must skip verification.
  kubectl -n kube-system patch deploy metrics-server --type=json \
    -p '[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
fi

echo "== local-path-provisioner $LOCAL_PATH"
if kubectl get storageclass local-path >/dev/null 2>&1; then
  echo "already installed, leaving it alone"
else
  kubectl apply -f "https://raw.githubusercontent.com/rancher/local-path-provisioner/$LOCAL_PATH/deploy/local-path-storage.yaml"
fi

echo "== Helm"
if ! command -v helm >/dev/null; then
  curl -fsSL -o /tmp/get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-4
  bash /tmp/get_helm.sh
fi
helm version --short

echo "== Traefik (Ingress controller), chart $TRAEFIK_CHART"
if kubectl -n traefik get deploy traefik >/dev/null 2>&1; then
  echo "already installed, leaving it alone"
else
  helm repo add traefik https://traefik.github.io/charts >/dev/null 2>&1 || true
  helm repo update traefik >/dev/null
  helm upgrade --install traefik traefik/traefik --version "$TRAEFIK_CHART" \
    --namespace traefik --create-namespace \
    --set service.type=NodePort
fi

echo "== podman and jq (image tasks)"
if ! command -v podman >/dev/null || ! command -v jq >/dev/null; then
  export DEBIAN_FRONTEND=noninteractive
  apt-get update -qq
  apt-get install -y -qq podman jq
fi
# Lets a short image name such as "busybox:1.36" in a Dockerfile resolve, as it does with docker.
mkdir -p /etc/containers/registries.conf.d
printf 'unqualified-search-registries = ["docker.io"]\n' >/etc/containers/registries.conf.d/ckad-lab.conf
podman --version

echo
echo "Waiting for add-ons to become ready ..."
kubectl -n kube-system rollout status deploy/metrics-server --timeout=180s
kubectl -n local-path-storage rollout status deploy/local-path-provisioner --timeout=180s
kubectl -n traefik rollout status deploy/traefik --timeout=180s
echo
kubectl get storageclass,ingressclass
echo
echo "Add-ons installed. Check with: sudo ckad doctor"
