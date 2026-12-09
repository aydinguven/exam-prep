#!/usr/bin/env bash
# Builds the practice cluster on the three lab VMs with kubeadm: cp1 as control plane, w1 and w2
# as workers, Calico as the Pod network. Building a cluster is not CKAD exam content, so this
# does it for you. Run on cp1 as the lab user, NOT with sudo:
#   bash ~/ckad-lab/cluster/build-cluster.sh
# Safe to re-run: a node that already has kubeadm is not prepared again, an existing control
# plane is not initialised again, and a worker that already joined is skipped.
set -euo pipefail

K8S_MINOR="v1.37"
CALICO="v3.33.1"
POD_CIDR="10.244.0.0/16"
WORKERS="w1 w2"

die() { echo "ERROR: $*" >&2; exit 1; }

[ "$(id -u)" -ne 0 ] || die "Run as the lab user (ubuntu), without sudo. The script uses sudo where it needs it."
[ "$(hostname -s)" = "cp1" ] || die "Run this on cp1."
for n in $WORKERS; do
  ssh -o BatchMode=yes -o ConnectTimeout=8 "$n" true 2>/dev/null || die "Cannot ssh to $n from cp1. Finish Lab setup first."
done

# Runs as root on each node. Follows kubernetes.io "Installing kubeadm".
PREP="$(cat <<EOF
set -euo pipefail
if command -v kubeadm >/dev/null 2>&1; then echo "kubeadm already installed, skipping node preparation"; exit 0; fi
export DEBIAN_FRONTEND=noninteractive
swapoff -a
sed -i '/\sswap\s/ s/^/#/' /etc/fstab
printf 'net.ipv4.ip_forward = 1\n' >/etc/sysctl.d/k8s.conf
sysctl --system >/dev/null
apt-get update -qq
apt-get install -y -qq containerd apt-transport-https ca-certificates curl gpg
mkdir -p /etc/containerd /etc/apt/keyrings
containerd config default >/etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
grep -q 'SystemdCgroup = true' /etc/containerd/config.toml || { echo "Could not set SystemdCgroup = true in /etc/containerd/config.toml" >&2; exit 1; }
systemctl restart containerd
systemctl enable containerd >/dev/null 2>&1
curl -fsSL https://pkgs.k8s.io/core:/stable:/$K8S_MINOR/deb/Release.key | gpg --dearmor --yes -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/$K8S_MINOR/deb/ /' >/etc/apt/sources.list.d/kubernetes.list
apt-get update -qq
apt-get install -y -qq kubelet kubeadm kubectl
apt-mark hold kubelet kubeadm kubectl >/dev/null
crictl config --set runtime-endpoint=unix:///run/containerd/containerd.sock
EOF
)"

echo "== Preparing cp1 (swap off, containerd, kubeadm $K8S_MINOR)"
printf '%s\n' "$PREP" | sudo bash -s
for n in $WORKERS; do
  echo "== Preparing $n"
  printf '%s\n' "$PREP" | ssh -o BatchMode=yes "$n" "sudo bash -s"
done

if [ -f /etc/kubernetes/admin.conf ]; then
  echo "== Control plane already initialised on cp1, skipping kubeadm init"
else
  echo "== kubeadm init on cp1 (takes a few minutes)"
  sudo kubeadm init --pod-network-cidr="$POD_CIDR" --kubernetes-version="$(kubeadm version -o short)"
fi

mkdir -p "$HOME/.kube"
sudo cp /etc/kubernetes/admin.conf "$HOME/.kube/config"
sudo chown "$(id -u):$(id -g)" "$HOME/.kube/config"

if kubectl get namespace tigera-operator >/dev/null 2>&1; then
  echo "== Calico already installed, skipping"
else
  echo "== Calico $CALICO (Pod network, enforces NetworkPolicy)"
  base="https://raw.githubusercontent.com/projectcalico/calico/$CALICO/manifests"
  kubectl create -f "$base/v3_projectcalico_org.yaml"
  kubectl create -f "$base/tigera-operator.yaml"
  curl -fsSL -o /tmp/custom-resources.yaml "$base/custom-resources.yaml"
  # Calico's default Pod range is 192.168.0.0/16, which collides with most home networks.
  sed -i "s#192.168.0.0/16#$POD_CIDR#" /tmp/custom-resources.yaml
  grep -q "cidr: $POD_CIDR" /tmp/custom-resources.yaml || die "Could not set the Pod range in Calico's custom-resources.yaml"
  kubectl create -f /tmp/custom-resources.yaml
fi

JOIN="$(sudo kubeadm token create --print-join-command)"
for n in $WORKERS; do
  if kubectl get node "$n" >/dev/null 2>&1; then
    echo "== $n already joined, skipping"
  else
    echo "== Joining $n"
    ssh -o BatchMode=yes "$n" "sudo $JOIN"
  fi
done

echo "== Waiting for the nodes to become Ready (Calico images take a few minutes)"
kubectl wait --for=condition=Ready node --all --timeout=900s
kubectl get nodes -o wide

cat <<'EOF'

The cluster is up. Next, still on cp1:
  sudo bash ~/ckad-lab/addons/install-addons.sh
  sudo ckad doctor
EOF
