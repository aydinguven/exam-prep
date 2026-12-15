---
id: arch-ha
title: Implement and configure a highly-available control plane
domain: architecture
competency: arch-ha
order: 5
minutes: 20
---

## The idea

The lab cluster has one control plane node. If `cp1` is down, running Pods keep running, but nothing can be changed, scheduled or healed: there is no API server to talk to. A **highly available (HA)** control plane removes that single point of failure by running the control plane on several nodes, normally three.

Three things have to be solved, and they are the whole topic:

1. **One address for many API servers.** Clients and kubelets must not point at one particular node. They use a **control plane endpoint**: a load balancer or virtual IP in front of all API servers.
2. **Several copies of etcd that agree.** etcd replicates its data between members and needs a majority, called **quorum**, to accept writes.
3. **Only one active controller manager and scheduler.** Every control plane node runs both, but they use **leader election**, so one is active and the others wait.

## Stacked or external etcd

| | Stacked etcd | External etcd |
|---|---|---|
| Where etcd runs | On each control plane node, as a static Pod next to the API server | On its own machines |
| Machines for a 3-member setup | 3 | 6 (3 control plane, 3 etcd) |
| Set up by | `kubeadm init` and `kubeadm join --control-plane`, automatically | You build the etcd cluster first, then tell kubeadm where it is |
| If one node dies | You lose an API server and an etcd member together | You lose one or the other |
| kubeadm default | Yes | No |

## What quorum means

etcd accepts a write only when more than half of all members confirm it. That majority is the quorum: `(members / 2) + 1`, rounded down.

| Members | Quorum | Members that may fail |
|---|---|---|
| 1 | 1 | 0 |
| 2 | 2 | 0 |
| 3 | 2 | 1 |
| 4 | 3 | 1 |
| 5 | 3 | 2 |

Two conclusions to remember. An even number buys nothing: four members tolerate one failure, the same as three, so clusters use 3 or 5. And losing quorum stops all writes: with two of three members gone, the last one still has the data but refuses changes, and the API server returns errors until a second member is back.

## Building it with kubeadm

The endpoint must exist before the first node is initialised. In a real setup it is a DNS name that resolves to a load balancer forwarding TCP port 6443 to all control plane nodes.

```bash
# First control plane node
sudo kubeadm init \
  --control-plane-endpoint "k8s-api.example.com:6443" \
  --upload-certs \
  --pod-network-cidr=10.244.0.0/16
```

- `--control-plane-endpoint` is written into every kubeconfig and certificate instead of the node's own address.
- `--upload-certs` stores the shared control plane certificates in the cluster, encrypted, as the Secret `kubeadm-certs` in `kube-system`. Without it you copy the CA files to each new control plane node by hand.

The output then contains **two** join commands. The one for control plane nodes has two extra flags:

```bash
# Further control plane nodes
sudo kubeadm join k8s-api.example.com:6443 --token abcdef.0123456789abcdef \
  --discovery-token-ca-cert-hash sha256:<hash> \
  --control-plane --certificate-key <key>

# Workers: the same line without the last two flags
sudo kubeadm join k8s-api.example.com:6443 --token abcdef.0123456789abcdef \
  --discovery-token-ca-cert-hash sha256:<hash>
```

`--control-plane` tells kubeadm to build an API server, controller manager, scheduler and (stacked) etcd member on this node. `--certificate-key` decrypts the uploaded certificates. The uploaded certificates and the key are deleted after **two hours**. To add a control plane node later, upload them again and print a new command:

```bash
sudo kubeadm init phase upload-certs --upload-certs      # prints a new certificate key
sudo kubeadm token create --print-join-command --certificate-key <key>   # prints the full control plane join command
```

For external etcd, the first node is initialised from a configuration file instead of flags:

```yaml
apiVersion: kubeadm.k8s.io/v1beta4
kind: ClusterConfiguration
kubernetesVersion: stable
controlPlaneEndpoint: "k8s-api.example.com:6443"
etcd:
  external:
    endpoints:
    - https://10.0.0.21:2379
    - https://10.0.0.22:2379
    - https://10.0.0.23:2379
    caFile: /etc/kubernetes/pki/etcd/ca.crt
    certFile: /etc/kubernetes/pki/apiserver-etcd-client.crt
    keyFile: /etc/kubernetes/pki/apiserver-etcd-client.key
```

```bash
sudo kubeadm init --config kubeadm-config.yaml --upload-certs
```

## Inspecting an HA control plane

```bash
kubectl get nodes -l node-role.kubernetes.io/control-plane       # how many control plane nodes
kubectl -n kube-system get pods -l component=etcd -o wide         # one etcd Pod per node means stacked
kubectl -n kube-system get cm kubeadm-config -o yaml | grep -A8 -E 'controlPlaneEndpoint|etcd:'
kubectl -n kube-system get lease kube-scheduler kube-controller-manager   # HOLDER is the current leader

# etcd's own view: members, leader, health
sudo etcdctl --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  member list -w table
```

Replace `member list` with `endpoint status --cluster -w table` to see which member is the leader, or `endpoint health --cluster` to test each one.

| Symptom | Likely cause |
|---|---|
| `kubectl` hangs or times out, every node affected | The endpoint (load balancer, DNS name) is down, or etcd lost quorum |
| Reads work for a while, writes fail with `etcdserver: no leader` or timeouts | etcd lost quorum |
| One control plane node `NotReady`, cluster works | Normal HA behaviour: the others carry on |

## Exam traps

- Believing two control plane nodes are safer than one. Two etcd members have a quorum of two: if either fails, writes stop.
- Leaving out `--control-plane` when joining. The node joins as a worker.
- Using a certificate key older than two hours. Upload the certificates again.
- A cluster initialised without `--control-plane-endpoint` has the first node's address everywhere. kubeadm does not support turning it into an HA cluster afterwards, so set the endpoint from the start.

## Find it in the docs

- [Options for highly available topology](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/ha-topology/)
- [Creating highly available clusters with kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/high-availability/)
- [Operating etcd clusters for Kubernetes](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/)

## Try it

The lab has a single control plane node, so this is about reading, not building:

```bash
kubectl get nodes -l node-role.kubernetes.io/control-plane
kubectl -n kube-system get pods -l tier=control-plane -o wide
kubectl -n kube-system get lease kube-scheduler kube-controller-manager
kubectl -n kube-system get cm kubeadm-config -o yaml | grep -E 'controlPlaneEndpoint|dataDir'
sudo etcdctl --endpoints=https://127.0.0.1:2379 --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt --key=/etc/kubernetes/pki/etcd/server.key \
  endpoint status --cluster -w table
```

One member, one leader, quorum of one: this cluster tolerates no control plane failure. There is no practice task for this topic; the speed cards cover the commands.
