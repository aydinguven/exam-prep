---
id: f-arch
title: How a cluster works
domain: foundations
competency: f-arch
order: 1
minutes: 30
---

## The idea

Kubernetes is a database of **wishes** plus a set of programs that keep making the wishes come true.

You never start a container yourself. You write down what you want ("three copies of nginx should be running") as an **object**, and hand it to the cluster. That written-down wish is the **desired state**. Programs called **controllers** then compare the desired state with what really exists and act on the difference. They never stop comparing. This endless compare-and-fix cycle is a **reconciliation loop**, and it is why a deleted Pod comes back and a crashed container restarts.

For the exam this means: almost every task is "change the desired state, then let the cluster work", and when something does not happen, one specific program in the chain did not do its job. Know the chain and you know where to look.

## The components

A cluster has two kinds of machines. The **control plane** node (`cp1` in the lab) makes decisions. The **worker** nodes (`w1`, `w2`) run your containers.

```text
              cp1 (control plane)                      w1, w2 (workers)

 kubectl --> kube-apiserver <-----------------------> kubelet --> containerd --> containers
               |    ^    ^                             kube-proxy  (Service rules)
               v    |    |                             CNI plugin  (Pod network)
             etcd   |    |
                    |    +-- kube-controller-manager
                    +------- kube-scheduler

 Everything talks to the API server. Only the API server talks to etcd.
```

| Component | Runs on | Job in one sentence |
|---|---|---|
| **kube-apiserver** | control plane | The front door: checks who you are, validates objects, stores them. Every other component talks only to it. |
| **etcd** | control plane | The key-value database holding every object. Lose etcd and you lose the cluster's memory. |
| **kube-scheduler** | control plane | Picks a node for each Pod that has none yet. |
| **kube-controller-manager** | control plane | Runs the built-in controllers (Deployment, ReplicaSet, Node, Job and more). |
| **kubelet** | every node | The node agent: watches for Pods assigned to its node and tells the runtime to start them. Reports node and Pod status. |
| **container runtime** (containerd) | every node | Pulls images and actually runs containers. |
| **kube-proxy** | every node | Programs packet rules on the node so a Service IP reaches the Pods behind it. |
| **CNI plugin** (Calico here) | every node | Gives each Pod an IP address and connects Pods across nodes. Also enforces NetworkPolicy. |
| **CoreDNS** | as Pods | Cluster DNS: turns a Service name into its IP. |

The kubelet and containerd also run on the control plane node; a **taint** (a "keep out" mark) stops ordinary Pods from being scheduled there.

## Where each piece runs on a kubeadm cluster

The lab cluster, like the exam clusters, is built with **kubeadm**. Where a component runs decides how you inspect and repair it, so learn this table by heart.

| Component | How it runs | Look at it with | Configured in |
|---|---|---|---|
| kubelet | systemd service on every node | `systemctl status kubelet`, `journalctl -u kubelet` | `/var/lib/kubelet/config.yaml` |
| containerd | systemd service on every node | `systemctl status containerd`, `crictl ps` | `/etc/containerd/config.toml` |
| kube-apiserver, etcd, kube-scheduler, kube-controller-manager | **static Pods** on `cp1` | `kubectl -n kube-system get pods`, `kubectl logs`, `crictl` | `/etc/kubernetes/manifests/*.yaml` |
| kube-proxy | DaemonSet (one Pod per node) | `kubectl -n kube-system get ds kube-proxy` | ConfigMap `kube-proxy` |
| CoreDNS | Deployment | `kubectl -n kube-system get deploy coredns` | ConfigMap `coredns` |

A **static Pod** is a Pod that the kubelet starts by itself from a YAML file in `/etc/kubernetes/manifests/`, without being told by the API server. The API server cannot schedule itself, so something has to start it. To change a control plane component you edit its file there; the kubelet notices and restarts the Pod. The copies you see in `kubectl get pods -n kube-system` (their names end in the node name, like `etcd-cp1`) are read-only mirrors.

The chain of dependencies is therefore: **systemd starts containerd and the kubelet, the kubelet starts the control plane, the control plane starts everything else.**

## What happens after kubectl apply

Follow one command through the whole system:

```bash
kubectl create deployment web --image=nginx:1.27 --replicas=3
```

1. **kubectl** reads your kubeconfig (`~/.kube/config`) to find the API server address and your credentials, then sends the Deployment object over HTTPS to port 6443.
2. The **API server** authenticates you, checks you are allowed (RBAC), validates the object and writes it to **etcd**. kubectl prints `deployment.apps/web created`. Nothing is running yet. Only the wish exists.
3. The **Deployment controller** (inside kube-controller-manager) is watching for Deployments. It sees a new one with no ReplicaSet, so it creates a **ReplicaSet** object asking for 3 Pods.
4. The **ReplicaSet controller** sees a ReplicaSet that wants 3 Pods and has 0, so it creates 3 **Pod** objects. They have no node yet and show `Pending`.
5. The **scheduler** is watching for Pods without a node. For each one it filters out nodes that cannot run it (taints, not enough CPU or memory) and writes the chosen node name into the Pod's `spec.nodeName`.
6. The **kubelet** on that node is watching for Pods assigned to it. It asks **containerd** to pull the image and start the containers. Before the containers start, the **CNI plugin** is called to give the Pod its network and IP address. Status becomes `ContainerCreating`.
7. The kubelet reports back to the API server: the Pod is `Running`, its IP is such-and-such. It keeps running the Pod's health checks and restarts containers that die.
8. If a Service selects these Pods, the control plane records their IPs in an **EndpointSlice**, **kube-proxy** on every node updates its rules, and **CoreDNS** answers for the Service name.

No component gives orders to another. Each one watches the API server for the objects it cares about and writes its result back.

## Using the chain to find faults

| What you see | Which link is broken | Where to look |
|---|---|---|
| `kubectl` says `connection refused` on port 6443 | API server (or etcd behind it) | On `cp1`: `sudo crictl ps -a`, files in `/etc/kubernetes/manifests/`, `journalctl -u kubelet` |
| Deployment exists, no Pods are created | controller-manager | `kubectl -n kube-system get pods`, its logs |
| Pods stay `Pending` with no node | scheduler is down, or no node fits | `kubectl describe pod` and read Events |
| Pod has a node but stays `ContainerCreating` | kubelet, runtime, image pull or CNI | `kubectl describe pod`, then the node |
| Node is `NotReady` | kubelet or containerd on that node | `ssh` to it, `systemctl status kubelet` |
| Pods run, Service name does not resolve | CoreDNS | `kubectl -n kube-system get pods -l k8s-app=kube-dns` |
| Name resolves, Service IP does not answer | kube-proxy, or the Service selects no Pods | `kubectl get endpointslices` |

## Exam traps

- Looking for the kubelet with `kubectl get pods`. It is not a Pod. Use `systemctl` and `journalctl` on the node.
- Trying `kubectl edit` on `kube-apiserver-cp1`. The mirror Pod cannot be changed; edit the file in `/etc/kubernetes/manifests/` instead.
- Panicking when `kubectl` stops answering after you edit the API server manifest. The kubelet is restarting it. Wait up to a minute, and if it does not come back, read `sudo crictl ps -a` and `sudo crictl logs <id>` on `cp1`.
- Thinking "created" means "running". It only means the object was stored. Check with `kubectl get`, and read the **Events** at the bottom of `kubectl describe`: they are each component telling you what it did or why it could not.

## Find it in the docs

- [Kubernetes components](https://kubernetes.io/docs/concepts/overview/components/)
- [Cluster architecture](https://kubernetes.io/docs/concepts/architecture/)
- [Controllers](https://kubernetes.io/docs/concepts/architecture/controller/)
- [Create static Pods](https://kubernetes.io/docs/tasks/configure-pod-container/static-pod/)

## Try it

See every component with your own eyes.

```bash
kubectl -n kube-system get pods -o wide

ls /etc/kubernetes/manifests/

systemctl status kubelet --no-pager
systemctl status containerd --no-pager

sudo crictl ps
```

Now watch the chain work in the events list:

```bash
kubectl create namespace arch-demo
kubectl -n arch-demo create deployment web --image=nginx:1.27 --replicas=3
kubectl -n arch-demo get deploy,rs,pods -o wide
kubectl -n arch-demo get events --sort-by=.metadata.creationTimestamp

# Reconciliation
kubectl -n arch-demo delete pod -l app=web --wait=false
kubectl -n arch-demo get pods

kubectl delete namespace arch-demo
```
