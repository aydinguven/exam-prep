---
id: net-pods
title: Understand connectivity between Pods
domain: networking
competency: net-pods
order: 1
minutes: 20
---

## The idea

Every Pod gets **its own IP address**. All containers inside one Pod share that address and talk to each other over `localhost`. Kubernetes then makes one promise, often called the **flat network**: any Pod can reach any other Pod directly on its Pod IP, on any node, without address translation (NAT) in between.

Kubernetes does not build this network itself. It hands the job to a **CNI plugin** (Container Network Interface). In the lab that is Calico. When the kubelet starts a Pod, it calls the plugin, and the plugin:

1. picks a free IP from the Pod network (10.244.0.0/16 here, cut into a small block per node),
2. creates a virtual cable (a veth pair) between the Pod and the node,
3. makes sure every node knows which node owns which block of Pod IPs.

So traffic between two Pods on the **same node** never leaves that node. Traffic between Pods on **different nodes** is routed (or tunnelled) from node to node by the plugin. For you as a user both cases look the same: you connect to the Pod IP.

Pod IPs are not stable. A recreated Pod gets a new one. That is why Services exist (next lesson). Still, testing a Pod IP directly is the quickest way to find out whether a problem sits in the Pod or in the Service in front of it.

## Find Pod IPs and nodes

```bash
kubectl get pods -o wide                       # IP and NODE columns
kubectl get pod web -o jsonpath='{.status.podIP}'
kubectl get pod web -o jsonpath='{.spec.nodeName}'
```

The plugin's configuration lives on every node in `/etc/cni/net.d/`, its binaries in `/opt/cni/bin/`. If no plugin is installed, nodes stay `NotReady` and new Pods hang in `ContainerCreating`.

## Test with a throwaway Pod

Node shells are a poor test bench. Test from inside the Pod network, with a Pod that deletes itself:

```bash
kubectl run tmp --rm -it --restart=Never --image=busybox:1.36 -- \
  wget -qO- -T 3 http://10.244.126.5:80
```

Why each part is there:

| Part | Meaning |
|---|---|
| `--rm` | delete the Pod when the command ends |
| `-it` | attach your terminal so you see the output |
| `--restart=Never` | create a bare Pod that runs once |
| `--` | everything after it is the command inside the container |
| `wget -qO- -T 3` | quiet, print the body to the screen, give up after 3 seconds |

Without `-T 3` a blocked connection hangs for minutes. For a port that does not speak HTTP use `nc -zv -w 3 <ip> <port>`. From an existing Pod, `kubectl exec <pod> -- <command>` does the same, if the image has the tools.

How to read the result:

| Result | Likely cause |
|---|---|
| Page content | Network and application are fine |
| `Connection refused` | The Pod is reachable but nothing listens on that port |
| `download timed out` | Packets are dropped: a NetworkPolicy, a wrong IP, or a broken CNI |
| `bad address` | You used a name and DNS failed, not the network |

## Container ports are informational

`containerPort` in a Pod spec is documentation. It opens nothing and blocks nothing. A process listening on port 8081 is reachable on 8081 even if the manifest says 8080 or lists no ports. The field matters in one case: when you give the port a `name`, a Service can refer to that name.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web
  labels:
    app: web
spec:
  containers:
  - name: nginx
    image: nginx:1.27
    ports:
    - name: http            # a Service may use targetPort: http
      containerPort: 80     # informational: nginx listens on 80 either way
```

To find the port a process really uses, read its configuration (`kubectl exec web -- nginx -T | grep listen`), or look at the ConfigMap the Pod mounts.

## hostNetwork

With `hostNetwork: true` a Pod does not get its own network namespace. It uses the node's: its IP is the node IP and its ports are opened on the node itself.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: node-agent
spec:
  hostNetwork: true
  dnsPolicy: ClusterFirstWithHostNet   # needed to resolve Service names
  containers:
  - name: agent
    image: nginx:1.27
```

kube-proxy, the CNI Pods and the static control plane Pods run this way. Two such Pods cannot use the same port on one node. If the port is declared as `containerPort`, the scheduler sees the clash and the second Pod stays `Pending`. If it is not declared, the second Pod starts and its process fails to bind the port.

## Exam traps

- Testing from the node instead of from a Pod. NetworkPolicy and DNS behave differently there.
- Forgetting `-T 3` and losing minutes on a hanging `wget`.
- Trusting `containerPort`. Check what the process listens on.
- Writing down a Pod IP, then deleting the Pod. The new Pod has a different IP.
- A leftover test Pod: `kubectl run tmp` fails with `AlreadyExists`. Use `--rm`, or delete it first.
- `--restart=Never` missing: the Pod gets restart policy `Always`, so a command that finishes is started again and again.

## Find it in the docs

- [Cluster networking](https://kubernetes.io/docs/concepts/cluster-administration/networking/)
- [Services, load balancing and networking](https://kubernetes.io/docs/concepts/services-networking/)
- [Network plugins](https://kubernetes.io/docs/concepts/extend-kubernetes/compute-storage-net/network-plugins/)
- [Debug running Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/)

## Try it

```bash
kubectl create namespace try-pods
kubectl -n try-pods run web --image=nginx:1.27
kubectl -n try-pods get pod web -o wide
IP=$(kubectl -n try-pods get pod web -o jsonpath='{.status.podIP}')

# Reach the Pod IP from another Pod (works from any node)
kubectl -n try-pods run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://$IP

# Wrong port: see what "refused" looks like
kubectl -n try-pods run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://$IP:8080

# Look at the CNI configuration on a node
ssh w1 ls /etc/cni/net.d/ /opt/cni/bin/

kubectl delete namespace try-pods
```

Then do the tasks for this topic.
