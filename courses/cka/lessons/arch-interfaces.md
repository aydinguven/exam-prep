---
id: arch-interfaces
title: Understand extension interfaces (CNI, CSI, CRI, etc.)
domain: architecture
competency: arch-interfaces
order: 7
minutes: 20
---

## The idea

Kubernetes itself cannot run a container, give a Pod an IP address, or attach a disk. It asks other software to do it, through three standard **interfaces**. Because the interfaces are standard, you can swap the software behind them (containerd or CRI-O, Calico or Cilium, any storage vendor) without changing Kubernetes.

| Interface | Stands for | Job | Who calls it | Here in the lab |
|---|---|---|---|---|
| **CRI** | Container Runtime Interface | Pull images, start and stop containers | the kubelet | containerd |
| **CNI** | Container Network Interface | Give each Pod a network interface and an IP | the container runtime | Calico |
| **CSI** | Container Storage Interface | Create, attach and mount volumes | the kubelet and controller Pods of the driver | none (local-path is not a CSI driver) |

The chain when a Pod starts on a node: the kubelet calls the runtime over CRI. The runtime creates the Pod's sandbox and runs the CNI plugin to wire up its network. If the Pod uses a CSI volume, the kubelet asks the CSI driver on that node to mount it. Then the containers start.

All three are configured **on the node**, in files, not in the API. That is why this topic is mostly about knowing where to look.

## CRI: the container runtime

The kubelet talks gRPC to the runtime over a local socket. The only setting that links them is the socket path.

```bash
kubectl get nodes -o wide                                   # CONTAINER-RUNTIME column: containerd://2.2.x
sudo sh -c 'grep -i endpoint /var/lib/kubelet/*.yaml /var/lib/kubelet/kubeadm-flags.env'
#   containerRuntimeEndpoint: unix:///var/run/containerd/containerd.sock
systemctl status containerd
sudo containerd config dump | less                          # the effective configuration
```

containerd's configuration file is `/etc/containerd/config.toml`. After a change: `sudo systemctl restart containerd`. The setting that matters most for Kubernetes is the cgroup driver, in containerd 2.x:

```toml
[plugins.'io.containerd.cri.v1.runtime'.containerd.runtimes.runc.options]
  SystemdCgroup = true
```

`crictl` is the command line client for any CRI runtime. It is what you use on a node when the kubelet or API server is broken and `kubectl` cannot help. It reads `/etc/crictl.yaml`:

```yaml
runtime-endpoint: unix:///run/containerd/containerd.sock
image-endpoint: unix:///run/containerd/containerd.sock
timeout: 10
```

```bash
sudo crictl info | head            # runtime status, including whether the network is ready
sudo crictl pods                   # Pod sandboxes
sudo crictl ps -a                  # containers, including exited ones
sudo crictl logs <container-id>
sudo crictl inspect <container-id>
sudo crictl images
```

If crictl complains that it cannot connect, the endpoint in `/etc/crictl.yaml` is wrong or containerd is down. You can also pass it once: `sudo crictl --runtime-endpoint unix:///run/containerd/containerd.sock ps`.

## CNI: Pod networking

A CNI plugin is a program on the node's disk. The runtime runs it each time a Pod sandbox is created or removed. Two directories matter:

```text
/etc/cni/net.d/     network configuration. The first file in alphabetical order wins.
/opt/cni/bin/       the plugin binaries named in that configuration
```

```bash
ls /etc/cni/net.d/                             # 10-calico.conflist  calico-kubeconfig
sudo cat /etc/cni/net.d/10-calico.conflist     # "plugins": [ { "type": "calico", ... }, ... ]
ls /opt/cni/bin/                               # calico  calico-ipam  portmap  bandwidth  loopback ...
sudo containerd config dump | grep -A6 "cni\]"   # where containerd looks for both
```

Each entry in `plugins` has a `type`, which is the file name of a binary in `/opt/cni/bin`. Nobody writes these files by hand. The network add-on runs a DaemonSet (here `calico-node` in `calico-system`) that installs them on every node. That explains the most common symptom:

| Symptom | Meaning |
|---|---|
| Node `NotReady`, `describe node` says `cni plugin not initialized` | `/etc/cni/net.d` is empty: no network add-on installed, or its DaemonSet Pod is not running on this node |
| Pod stuck in `ContainerCreating`, event `failed to find plugin "calico" in path [/opt/cni/bin]` | The binary is missing |
| Pods run but cannot reach Pods on other nodes | The add-on itself is unhealthy; look at its Pods and logs |

Which plugin a cluster uses also decides whether NetworkPolicy is enforced. Calico does.

## CSI: storage

A CSI driver is not a file on the node. It is installed like any workload: a controller Deployment (creates and attaches volumes) and a node DaemonSet (mounts them). It announces itself with API objects:

```bash
kubectl get csidrivers                 # one object per installed driver
kubectl get csinodes                   # per node: which drivers are registered there
kubectl get storageclass               # PROVISIONER is the driver's name
kubectl get volumeattachments          # which volume is attached to which node
```

A `CSIDriver` object looks like this. You rarely write one; the driver's installation creates it.

```yaml
apiVersion: storage.k8s.io/v1
kind: CSIDriver
metadata:
  name: csi.example.com
spec:
  attachRequired: true
  podInfoOnMount: false
  volumeLifecycleModes:
  - Persistent
```

The link to your work is the StorageClass: its `provisioner` field holds the driver name, and a PersistentVolumeClaim that uses the class makes the driver create a volume. On the node, the kubelet finds drivers through sockets under `/var/lib/kubelet/plugins/`.

## The other extension points

The exam objective says "etc.". The ones worth a sentence each: **CRDs** add new API types (next lesson), **device plugins** offer hardware such as GPUs to the kubelet, and a **RuntimeClass** picks between several runtime handlers configured in containerd.

## Exam traps

- Looking for the runtime or CNI with `kubectl`. They are files and services on the node: `ssh` first.
- `crictl` without `sudo`, or with a wrong endpoint, and concluding that no containers run.
- Thinking the kubelet calls the CNI plugin. The runtime does, which is why a broken CNI shows up as sandbox creation errors.
- Mixing up the two directories: configuration in `/etc/cni/net.d`, binaries in `/opt/cni/bin`.
- Expecting `kubectl get csidrivers` to list something on every cluster. It is empty when no CSI driver is installed.

## Find it in the docs

- [Container Runtime Interface (CRI)](https://kubernetes.io/docs/concepts/architecture/cri/)
- [Container runtimes](https://kubernetes.io/docs/setup/production-environment/container-runtimes/)
- [Network plugins](https://kubernetes.io/docs/concepts/extend-kubernetes/compute-storage-net/network-plugins/)
- [Debugging Kubernetes nodes with crictl](https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/)
- [Volumes: CSI](https://kubernetes.io/docs/concepts/storage/volumes/#csi)

## Try it

```bash
kubectl get nodes -o wide
kubectl get csidrivers,csinodes
kubectl get storageclass
ssh w1
cat /etc/crictl.yaml
sudo crictl info | grep -i -A3 network
sudo crictl pods | head
ls /etc/cni/net.d/ /opt/cni/bin/
sudo containerd config dump | grep -E 'SystemdCgroup|conf_dir|bin_dir'
exit
```

Then do the task for this topic.
