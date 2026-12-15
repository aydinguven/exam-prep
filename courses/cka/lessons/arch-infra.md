---
id: arch-infra
title: Prepare underlying infrastructure for installing a Kubernetes cluster
domain: architecture
competency: arch-infra
order: 1
minutes: 22
---

## The idea

kubeadm does not turn a bare machine into a node. It expects a Linux host that is already prepared, and it runs **preflight checks** that stop with an error when something is missing. "Preparing the infrastructure" means doing that work on every machine, control plane and worker alike:

1. The machine itself is suitable: enough CPU and memory, a unique identity, and the right network ports reachable.
2. The kernel is set up: swap off, IP forwarding on.
3. A **container runtime** (containerd) is installed and uses the same cgroup driver as the kubelet.
4. The packages `kubeadm`, `kubelet` and `kubectl` are installed and held at one version.

Only then do `kubeadm init` and `kubeadm join` work. On the exam you may be handed a node where one of these steps was skipped or undone.

## The machine

| Requirement | Detail |
|---|---|
| Size | 2 CPUs and 2 GB RAM or more for a control plane node |
| Identity | Unique hostname, MAC address and `/sys/class/dmi/id/product_uuid` per node (cloned VMs can share them) |
| Network | Every node can reach every other node |
| Ports, control plane | 6443 (API server), 2379-2380 (etcd), 10250 (kubelet), 10257 (controller manager), 10259 (scheduler) |
| Ports, worker | 10250 (kubelet), 10256 (kube-proxy), 30000-32767 (NodePort Services) |

```bash
hostname
ip link                                   # MAC addresses
sudo cat /sys/class/dmi/id/product_uuid
nc -zv cp1 6443                           # is the API server port reachable from here?
```

## Swap and IP forwarding

The kubelet refuses to start while swap is active (its default is `failSwapOn: true`). Switch it off now, and keep it off after a reboot:

```bash
sudo swapoff -a                           # now
sudo sed -i '/swap/ s/^/#/' /etc/fstab    # at boot: comment out the swap line
swapon --show                             # prints nothing when swap is off
```

A node routes packets between Pods and the rest of the network, so the kernel must forward IPv4 packets. `sysctl -w` changes the running kernel only; a file in `/etc/sysctl.d/` is read at every boot:

```bash
cat <<EOF | sudo tee /etc/sysctl.d/k8s.conf
net.ipv4.ip_forward = 1
EOF
sudo sysctl --system                      # load all sysctl files now
sysctl net.ipv4.ip_forward                # net.ipv4.ip_forward = 1
```

These two are the only kernel prerequisites the v1.37 docs list. Older guides also load the `br_netfilter` module and set two `bridge-nf-call` parameters; that is no longer required by the docs.

## The container runtime

The kubelet starts containers through a runtime. Install containerd and make it use the **systemd cgroup driver**, because the kubelet on a kubeadm cluster uses systemd too. If the two disagree, Pods are unstable or the kubelet fails.

```bash
sudo apt-get update && sudo apt-get install -y containerd
sudo mkdir -p /etc/containerd
containerd config default | sudo tee /etc/containerd/config.toml >/dev/null
sudo vim /etc/containerd/config.toml
```

In containerd 2.x the setting is in this section:

```toml
[plugins.'io.containerd.cri.v1.runtime'.containerd.runtimes.runc.options]
  SystemdCgroup = true
```

```bash
sudo systemctl restart containerd
sudo systemctl enable containerd
```

In the same file, `cri` must not be listed in `disabled_plugins`, or the kubelet cannot talk to containerd.

### Another runtime, or a package file

The kubelet talks to the runtime through a socket of the Container Runtime Interface (CRI):

| Runtime | CRI socket |
|---|---|
| containerd | `unix:///var/run/containerd/containerd.sock` |
| CRI-O | `unix:///var/run/crio/crio.sock` |
| Docker Engine with cri-dockerd | `unix:///var/run/cri-dockerd.sock` |

Docker Engine does not speak CRI itself. It needs the adapter **cri-dockerd** installed next to it. A task may hand you such a package as a file. Install it and start its service:

```bash
sudo dpkg -i ~/cri-dockerd.deb                       # install a local .deb file
systemctl list-unit-files | grep -i cri              # the unit it brought, here cri-docker.service
sudo systemctl enable --now cri-docker.service       # start now and at every boot
```

When a machine has more than one runtime, kubeadm does not guess. Name the socket: `sudo kubeadm init --cri-socket unix:///var/run/cri-dockerd.sock`, and the same flag on `kubeadm join`.

## kubeadm, kubelet and kubectl

The packages come from the Kubernetes project's own repository, which has one URL per minor version:

```bash
sudo apt-get install -y apt-transport-https ca-certificates curl gpg
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.37/deb/Release.key | \
  sudo gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.37/deb/ /' | \
  sudo tee /etc/apt/sources.list.d/kubernetes.list

sudo apt-get update
sudo apt-get install -y kubelet kubeadm kubectl
sudo apt-mark hold kubelet kubeadm kubectl      # no accidental upgrades
sudo systemctl enable --now kubelet
```

Until `kubeadm init` or `kubeadm join` has run, the kubelet restarts every few seconds because it has no configuration yet. That is expected.

What each piece does:

| Package | Role |
|---|---|
| `kubeadm` | Builds and upgrades the cluster. Runs only when you call it. |
| `kubelet` | The node agent, a systemd service on every node. |
| `kubectl` | The client. Only needed where you type commands. |

## Checking a node quickly

| Check | Command | Healthy answer |
|---|---|---|
| Swap | `swapon --show` | no output |
| Swap at boot | `grep swap /etc/fstab` | nothing, or a commented line |
| Forwarding | `sysctl net.ipv4.ip_forward` | `= 1` |
| Forwarding at boot | `grep -r ip_forward /etc/sysctl.d/ /etc/sysctl.conf` | a line with `= 1` |
| Runtime | `systemctl is-active containerd` | `active` |
| cgroup driver | `sudo containerd config dump \| grep SystemdCgroup` | `true` |
| Packages | `kubeadm version -o short`, `kubelet --version` | the same version |
| Held | `apt-mark showhold` | all three listed |

## Exam traps

- Fixing only the present. `swapoff -a` and `sysctl -w` are gone after a reboot. If the task says "persistent" or "after reboot", edit `/etc/fstab` and write a file in `/etc/sysctl.d/`.
- Editing `config.toml` and forgetting `systemctl restart containerd`.
- Writing the sysctl file and forgetting `sysctl --system`, so the running value is still 0.
- Installing packages from a repository for the wrong minor version. The version is in the URL in `/etc/apt/sources.list.d/kubernetes.list`.
- Doing the work on `cp1` when the task names another node. Check the prompt.

## Find it in the docs

- [Installing kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/)
- [Container runtimes](https://kubernetes.io/docs/setup/production-environment/container-runtimes/)
- [Ports and protocols](https://kubernetes.io/docs/reference/networking/ports-and-protocols/)

## Try it

Read-only checks on a worker of the lab cluster:

```bash
ssh w1
swapon --show
grep swap /etc/fstab
sysctl net.ipv4.ip_forward
grep -r ip_forward /etc/sysctl.d/ /etc/sysctl.conf
sudo containerd config dump | grep SystemdCgroup
apt-mark showhold
cat /etc/apt/sources.list.d/kubernetes.list
exit
```

Then do the task for this topic.
