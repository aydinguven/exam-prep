---
id: arch-kubeadm
title: Create and manage Kubernetes clusters using kubeadm
domain: architecture
competency: arch-kubeadm
order: 2
minutes: 25
---

## The idea

`kubeadm` is the tool that turns prepared machines into a cluster. It has three jobs you must know:

- `kubeadm init` on the first machine creates the **control plane**: certificates, kubeconfig files, and the static Pods for etcd, the API server, the controller manager and the scheduler.
- `kubeadm join` on every other machine makes it a node of that cluster.
- `kubeadm token`, `kubeadm config`, `kubeadm certs`, `kubeadm upgrade` and `kubeadm reset` manage the cluster afterwards.

kubeadm does **not** install the container runtime, the kubelet, or the Pod network. The first two must exist before (see the previous lesson); the network plugin is installed right after `init`.

## Creating the control plane

```bash
sudo kubeadm init \
  --pod-network-cidr=10.244.0.0/16 \
  --control-plane-endpoint=cp1:6443
```

| Flag | Meaning |
|---|---|
| `--pod-network-cidr` | The IP range for Pods. Must match the range the network plugin is configured with, and must not overlap your node network. This lab uses 10.244.0.0/16. |
| `--service-cidr` | The range for Service IPs. Default 10.96.0.0/12. |
| `--control-plane-endpoint` | A stable name or address for the API server. Needed if more control plane nodes may be added later. |
| `--apiserver-advertise-address` | Which of the node's IPs the API server announces, for machines with several interfaces. |
| `--kubernetes-version` | A specific version instead of the newest one kubeadm knows. |
| `--config file.yaml` | All of the above in a file instead of flags. |

When `init` finishes it prints three things. Read them, because they are your next steps:

```bash
# 1. Make kubectl work for your user
mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config

# 2. Install a Pod network add-on (the node stays NotReady until you do)
kubectl apply -f <manifest-of-the-network-plugin>

# 3. The join command for the other machines
kubeadm join cp1:6443 --token abcdef.0123456789abcdef \
  --discovery-token-ca-cert-hash sha256:<hash>
```

The same settings as a configuration file, which is what `--config` takes:

```yaml
apiVersion: kubeadm.k8s.io/v1beta4
kind: ClusterConfiguration
kubernetesVersion: v1.37.3
controlPlaneEndpoint: "cp1:6443"
networking:
  podSubnet: 10.244.0.0/16
  serviceSubnet: 10.96.0.0/12
```

## Joining nodes and bootstrap tokens

A join needs two secrets. The **token** lets the new kubelet ask the cluster for a certificate. The **CA certificate hash** lets the new node verify it is talking to the right cluster. Tokens expire after 24 hours by default, so the command printed by `init` is usually useless a day later. Print a fresh one on the control plane:

```bash
sudo kubeadm token create --print-join-command
sudo kubeadm token create --ttl 2h --print-join-command    # shorter lifetime
sudo kubeadm token list
sudo kubeadm token delete abcdef.0123456789abcdef
```

Run the printed command with `sudo` on the new machine. Three flags that `init` and `join` share: `--node-name` registers the node under another name than its hostname, `--cri-socket` names the container runtime when the machine has more than one, and `--ignore-preflight-errors=<check>` turns one failed check into a warning. Back on the control plane, `kubectl get nodes` shows it within a minute.

To remove a node: `kubectl drain <node> --ignore-daemonsets --delete-emptydir-data`, then `sudo kubeadm reset` on that machine (it undoes what `init` or `join` did there), then `kubectl delete node <node>`.

## What kubeadm leaves on disk

```text
/etc/kubernetes/manifests/      static Pods: etcd, kube-apiserver, kube-controller-manager, kube-scheduler
/etc/kubernetes/pki/            certificates and keys; etcd's are in pki/etcd/
/etc/kubernetes/admin.conf      cluster-admin kubeconfig
/etc/kubernetes/kubelet.conf    the kubelet's kubeconfig (on every node)
/var/lib/kubelet/config.yaml    the kubelet's configuration (on every node)
/var/lib/etcd/                  etcd's data
```

A **static Pod** is a Pod the kubelet starts from a file in `/etc/kubernetes/manifests`, without the API server. That is how the control plane can start before there is a control plane. To change an API server flag you edit its manifest; the kubelet notices and restarts the Pod.

## Reading how a cluster was built

`init` stores its configuration in the cluster, and later kubeadm commands read it from there:

```bash
kubectl -n kube-system get cm kubeadm-config -o yaml    # version, podSubnet, serviceSubnet, endpoint
kubectl -n kube-system get cm kubelet-config -o yaml    # the kubelet settings every node gets
kubeadm config print init-defaults                      # a template for a config file
sudo kubeadm certs check-expiration                     # every certificate and when it expires
kubeadm version -o short
kubeadm config images list                              # the images this version needs (pull: kubeadm config images pull)
```

To change a setting on a running cluster, edit the ConfigMap, not only a file on one node:

```bash
kubectl -n kube-system edit cm kubelet-config           # for example maxPods
sudo kubeadm upgrade node phase kubelet-config          # on each node: rewrite /var/lib/kubelet/config.yaml from it
sudo systemctl restart kubelet
```

A change made only in `/var/lib/kubelet/config.yaml` works until the next `kubeadm upgrade`, which overwrites the file from the ConfigMap.

## When init or join fails

| Message | Cause | Fix |
|---|---|---|
| `[WARNING Swap]`, then init waits for the kubelet and times out | Swap is on, so the kubelet refuses to start | `sudo swapoff -a`, remove it from `/etc/fstab` |
| `[ERROR FileContent--proc-sys-net-ipv4-ip_forward]` | Forwarding is off | `sudo sysctl -w net.ipv4.ip_forward=1` and make it persistent |
| `[ERROR CRI]` | containerd is not running, or its CRI plugin is disabled | Start containerd, check `/etc/containerd/config.toml` |
| `[ERROR FileAvailable...]`, `Port 10250 is in use` | The machine was already initialised or joined | `sudo kubeadm reset`, then try again |
| Join hangs, then `could not find a JWS signature` or `token ... is invalid` | The token expired | Create a new one |

## Exam traps

- Running `kubeadm` without `sudo`. It needs root for almost everything.
- Running the join command on the control plane, or the token command on the worker. Tokens are created where `admin.conf` is.
- Forgetting the network add-on and then debugging a `NotReady` node. Look at `kubectl describe node`: "cni plugin not initialized" says it all.
- Assembling a join command by hand. `--print-join-command` is faster and cannot be wrong.
- Editing a file in `/etc/kubernetes/manifests` and leaving a backup copy in the same directory. The kubelet runs every file there.

## Find it in the docs

- [Creating a cluster with kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/create-cluster-kubeadm/)
- [kubeadm init](https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-init/)
- [kubeadm join](https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-join/)
- [kubeadm token](https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-token/)

## Try it

All read-only, on `cp1`:

```bash
sudo ls /etc/kubernetes /etc/kubernetes/manifests /etc/kubernetes/pki
kubectl -n kube-system get cm kubeadm-config -o yaml
kubectl -n kube-system get pods -o wide | grep cp1
sudo kubeadm token list
kubeadm config print init-defaults | head -40
```

Then do the tasks for this topic.
