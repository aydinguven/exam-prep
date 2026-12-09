---
id: build-cluster
title: Build the cluster with kubeadm
---

You install Kubernetes **v1.36** here, on purpose: later you upgrade it to v1.37, the exam version, which is a classic exam task. Type the commands, do not paste whole blocks blindly, and read what each one does. Read the lessons *Prepare underlying infrastructure* and *Create and manage clusters using kubeadm* alongside.

In the exam you may open [Installing kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/) and [Creating a cluster with kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/create-cluster-kubeadm/). Keep them open now and find each step there, so you know where to look on the day.

## Part 1: on all three nodes

Do this on `cp1`, `w1` and `w2`. Open three terminals, or finish one node and repeat.

### Swap off, forwarding on

The kubelet refuses to start with swap enabled, and nodes must forward packets between Pods.

```bash
sudo swapoff -a
sudo sed -i '/\sswap\s/ s/^/#/' /etc/fstab

cat <<EOF | sudo tee /etc/sysctl.d/k8s.conf
net.ipv4.ip_forward = 1
EOF
sudo sysctl --system
sysctl net.ipv4.ip_forward
```

### Container runtime: containerd

Kubernetes does not run containers itself. The kubelet asks a runtime to do it through the CRI (Container Runtime Interface).

```bash
sudo apt-get update
sudo apt-get install -y containerd
sudo mkdir -p /etc/containerd
containerd config default | sudo tee /etc/containerd/config.toml >/dev/null
sudo sed -i 's/SystemdCgroup = false/SystemdCgroup = true/' /etc/containerd/config.toml
grep -n SystemdCgroup /etc/containerd/config.toml
sudo systemctl restart containerd
sudo systemctl enable containerd
```

The `grep` must print a line with `SystemdCgroup = true`. Ubuntu uses systemd to manage cgroups, and the kubelet and the runtime must agree on that. If the grep prints nothing, add the setting by hand under the runc options section, then restart containerd:

```toml
[plugins.'io.containerd.cri.v1.runtime'.containerd.runtimes.runc.options]
  SystemdCgroup = true
```

### kubeadm, kubelet, kubectl

```bash
sudo apt-get install -y apt-transport-https ca-certificates curl gpg
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.36/deb/Release.key | sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.36/deb/ /' | sudo tee /etc/apt/sources.list.d/kubernetes.list
sudo apt-get update
sudo apt-get install -y kubelet kubeadm kubectl
sudo apt-mark hold kubelet kubeadm kubectl
kubeadm version -o short
sudo crictl config --set runtime-endpoint=unix:///run/containerd/containerd.sock
```

- The last line tells `crictl` (the runtime's own command-line client, installed with kubeadm) where containerd listens, so `sudo crictl ps` works without extra flags.
- **kubeadm** builds and upgrades the cluster. **kubelet** is the node agent. **kubectl** is the client.
- `apt-mark hold` stops a routine `apt upgrade` from changing the version behind your back.
- `systemctl status kubelet` now shows it restarting in a loop. That is expected: it has no configuration until `kubeadm init` or `join` gives it one.

## Part 2: create the control plane (cp1 only)

```bash
sudo kubeadm init \
  --pod-network-cidr=10.244.0.0/16 \
  --kubernetes-version="$(kubeadm version -o short)"
```

This takes a couple of minutes. It generates certificates under `/etc/kubernetes/pki`, writes static Pod manifests for etcd, the API server, the controller manager and the scheduler to `/etc/kubernetes/manifests`, and configures the kubelet, which starts them.

At the end it prints two things. First, how to give your user access:

```bash
mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config
kubectl get nodes
```

`cp1` shows `NotReady`. Look at why: `kubectl describe node cp1 | grep -i -A3 ready`. There is no Pod network yet.

Second, a `kubeadm join ...` line. You can always print a new one:

```bash
kubeadm token create --print-join-command
```

## Part 3: install the Pod network (cp1)

Kubernetes leaves Pod networking to a CNI plugin. This lab uses Calico because it enforces NetworkPolicy, which the exam tests.

The Pod range must not overlap the network your nodes sit on. Calico's own default is `192.168.0.0/16`, which is also what most home LANs use, so this lab uses `10.244.0.0/16` instead: you gave it to `kubeadm init`, and you now give Calico the same range by editing its configuration before applying it.

```bash
kubectl create -f https://raw.githubusercontent.com/projectcalico/calico/v3.33.1/manifests/v3_projectcalico_org.yaml
kubectl create -f https://raw.githubusercontent.com/projectcalico/calico/v3.33.1/manifests/tigera-operator.yaml
curl -fsSLO https://raw.githubusercontent.com/projectcalico/calico/v3.33.1/manifests/custom-resources.yaml
sed -i 's#192.168.0.0/16#10.244.0.0/16#' custom-resources.yaml
grep cidr custom-resources.yaml
kubectl create -f custom-resources.yaml
kubectl get tigerastatus -w
```

The `grep` must show `cidr: 10.244.0.0/16`. Wait until everything is `AVAILABLE True` (a few minutes, Ctrl+C to stop watching). Then `kubectl get nodes` shows `cp1` as `Ready`.

If your LAN happens to use `10.244.x.x`, pick another private range for both commands, for example `172.20.0.0/16`.

## Part 4: join the workers (w1 and w2)

On each worker, run the join line from `kubeadm init` with `sudo`:

```bash
sudo kubeadm join 192.168.1.201:6443 --token ... --discovery-token-ca-cert-hash sha256:...
```

Back on `cp1`:

```bash
kubectl get nodes -o wide
kubectl get pods -A
```

Three nodes `Ready`, all Pods `Running`. You have built a cluster.

## Part 5: install the lab tools and add-ons

From PowerShell on your PC, sync the lab folder to `cp1` and install `cka` in one step (repeat this any time the task files change):

```powershell
npm run sync-lab -- cka ubuntu@IP_OF_CP1
```

Or copy it manually: `npm run assemble-lab -- cka` writes the lab folder to `E:\Projects\exam-prep\build\lab\cka`; copy it with `scp -r E:\Projects\exam-prep\build\lab\cka ubuntu@IP_OF_CP1:lab` (remove an older `~/lab` on `cp1` first) and then run `sudo bash ~/lab/install.sh` on `cp1`.

Next, install the add-ons on `cp1`:

```bash
sudo bash ~/lab/addons/install-addons.sh
```

The installer gives you the `cka` command and the exam-style `k` alias with completion. `install-addons.sh` installs what the tasks rely on:

| Add-on | Why |
|---|---|
| metrics-server | `kubectl top` and autoscaling |
| local-path-provisioner | dynamic storage (StorageClass `local-path`) |
| Helm | exam content |
| Gateway API CRDs | exam content |
| Traefik | Ingress and Gateway controller (classes named `traefik`) |
| etcdctl, etcdutl | etcd backup and restore |

Open a new shell and check:

```bash
k get nodes
k top nodes
sudo cka doctor
```

You can also enter `ubuntu@IP_OF_CP1` under **Settings -> Lab connection** in the app to run `cka setup`, `cka check` (`-v` for verbose failure output), `cka reset`, and `sync-lab` directly from task and exam pages while `npm run dev` is running.

## Part 6: snapshot

On the Proxmox host:

```bash
cd /root/cka-lab && ./snap.sh save clean-cluster
```

This is the state you return to whenever the cluster is beyond repair.

## Do it again

Building a cluster once with a guide is not the same as being able to do it. Before the exam, roll back to `fresh-vms` at least once and rebuild using only the kubernetes.io pages. Save `clean-cluster` first under another name if you want to keep it.

## If something goes wrong

| Symptom | Cause and fix |
|---|---|
| `kubeadm init` fails preflight on swap | `sudo swapoff -a`, then run it again |
| `kubeadm init` times out waiting for the control plane | Almost always the cgroup setting. Check `SystemdCgroup = true`, restart containerd, `sudo kubeadm reset -f`, and init again |
| Join token expired (after 24 hours) | `kubeadm token create --print-join-command` on `cp1` |
| Node stays `NotReady` after joining | `kubectl -n calico-system get pods -o wide`; give the node's Calico Pod time to pull its image |
| You want to start over on one node | `sudo kubeadm reset -f`, then init or join again |
