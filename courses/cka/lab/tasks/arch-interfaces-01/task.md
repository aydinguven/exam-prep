---
id: arch-interfaces-01
title: Find a node's container runtime and network plugin
domain: architecture
competency: arch-interfaces
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Container Runtime Interface (CRI)
    url: https://kubernetes.io/docs/concepts/architecture/cri/
  - label: Network plugins
    url: https://kubernetes.io/docs/concepts/extend-kubernetes/compute-storage-net/network-plugins/
  - label: Debugging Kubernetes nodes with crictl
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/crictl/
---

## Task

Document how worker node `w1` is wired to its container runtime and its network plugin.

Create the file `/opt/cka/arch-interfaces-01/w1-runtime.txt` **on `cp1`** with exactly these four lines, each in the form `key=value` with no spaces:

- `runtimeVersion=` the container runtime and version of `w1` exactly as the node reports it to the cluster (for example `containerd://1.7.2`)
- `runtimeEndpoint=` the CRI socket the kubelet on `w1` uses, as a URL starting with `unix://`
- `cniConfigFile=` the file name (without directory) of the CNI network configuration that is active on `w1`
- `cniPluginType=` the `type` of the first plugin listed in that configuration file

Change nothing on `w1`.

## Hints

### Hint

The first value is in the API: `kubectl get nodes -o wide` has a `CONTAINER-RUNTIME` column. The other three are on the node itself.

### Hint

The kubelet's settings are in `/var/lib/kubelet/` (`config.yaml`, and extra flags in `kubeadm-flags.env`); search them for the word `endpoint`. The directory is readable by root only, so let root expand the file names: `sudo sh -c 'grep -i endpoint /var/lib/kubelet/*.yaml'`. `crictl` uses the same socket, see `/etc/crictl.yaml`.

### Hint

The runtime reads CNI configuration from `/etc/cni/net.d/` and uses the first file in alphabetical order that ends in `.conf`, `.conflist` or `.json`. Open it and find the `plugins` list. The plugin binaries of that name live in `/opt/cni/bin/`.

## Checks

- w1-runtime.txt has the runtime version that node w1 reports
- w1-runtime.txt has the containerd CRI socket as a unix:// URL
- w1-runtime.txt names the active CNI configuration file on w1
- w1-runtime.txt names the type of the first CNI plugin

## Solution

```bash
kubectl get node w1 -o wide                    # CONTAINER-RUNTIME column
kubectl get node w1 -o jsonpath='{.status.nodeInfo.containerRuntimeVersion}{"\n"}'

ssh w1
sudo sh -c 'grep -i endpoint /var/lib/kubelet/*.yaml /var/lib/kubelet/kubeadm-flags.env'
#   containerRuntimeEndpoint: unix:///var/run/containerd/containerd.sock
cat /etc/crictl.yaml                                  # crictl uses the same socket
ls /etc/cni/net.d/                                    # 10-calico.conflist  calico-kubeconfig
sudo cat /etc/cni/net.d/10-calico.conflist            # the first entry under "plugins" has "type": "calico"
ls /opt/cni/bin/                                      # calico, calico-ipam, portmap, ...
exit

cat > /opt/cka/arch-interfaces-01/w1-runtime.txt <<EOF
runtimeVersion=containerd://2.2.1
runtimeEndpoint=unix:///var/run/containerd/containerd.sock
cniConfigFile=10-calico.conflist
cniPluginType=calico
EOF
```

Write the version your own node reports. For the socket, `/var/run/containerd/containerd.sock` and `/run/containerd/containerd.sock` are the same file (`/var/run` is a link to `/run`); both are accepted.

Why it works: the kubelet does not run containers or set up Pod networking itself. It calls the container runtime through the CRI, a gRPC API on a local socket, and the socket's path is the only thing the kubelet needs to know (`containerRuntimeEndpoint`). The runtime in turn sets up each Pod's network by running CNI plugins: it reads the first configuration file in `/etc/cni/net.d/` and executes the binary named by each plugin's `type` from `/opt/cni/bin/`. On this cluster Calico installed both the configuration file and the binaries.
