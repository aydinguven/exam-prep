---
id: net-dns
title: Understand and use CoreDNS
domain: networking
competency: net-dns
order: 3
minutes: 22
---

## The idea

Nobody types ClusterIPs. Inside the cluster, names are answered by **CoreDNS**, a DNS server that watches the API server and knows every Service. In a kubeadm cluster it consists of three objects in `kube-system`:

| Object | Name | Purpose |
|---|---|---|
| Deployment | `coredns` | two Pods, labelled `k8s-app=kube-dns` |
| Service | `kube-dns` | the stable IP of the DNS server, 10.96.0.10 here |
| ConfigMap | `coredns` | the configuration file, called the **Corefile** |

The kubelet writes `/etc/resolv.conf` into every Pod. It points at the `kube-dns` Service and adds search domains, which is why short names work:

```text
nameserver 10.96.0.10
search <pod-namespace>.svc.cluster.local svc.cluster.local cluster.local
options ndots:5
```

## Name forms

| Name | Works from |
|---|---|
| `web` | Pods in the same namespace only |
| `web.shop` | any namespace (`<service>.<namespace>`) |
| `web.shop.svc.cluster.local` | anywhere. This is the fully qualified name (FQDN) |
| `10-244-1-7.shop.pod.cluster.local` | a Pod by IP, dots written as dashes |
| `db-0.db.shop.svc.cluster.local` | one Pod behind a headless Service (StatefulSet) |

A normal Service name resolves to its ClusterIP. A headless Service name resolves to the IPs of its Pods.

## Look up names

```bash
kubectl run tmp --rm -it --restart=Never --image=busybox:1.36 -- \
  nslookup web.shop.svc.cluster.local
kubectl exec <pod> -- cat /etc/resolv.conf
```

In busybox, use the full name with `nslookup`. Short names may print confusing `NXDOMAIN` lines before the answer.

## dnsPolicy

The Pod field `dnsPolicy` decides what goes into `/etc/resolv.conf`:

| Value | Effect |
|---|---|
| `ClusterFirst` (default) | use CoreDNS |
| `Default` | copy the node's resolver settings. Service names do not resolve |
| `ClusterFirstWithHostNet` | CoreDNS for Pods with `hostNetwork: true` |
| `None` | nothing automatic. You supply everything in `dnsConfig` |

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: custom-dns
spec:
  dnsPolicy: None
  dnsConfig:
    nameservers:
    - 10.96.0.10
    searches:
    - shop.svc.cluster.local
    options:
    - name: ndots
      value: "2"
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "3600"]
```

## The Corefile

```bash
kubectl -n kube-system get configmap coredns -o yaml
```

This is the kubeadm default with two additions, each marked with a comment:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: coredns
  namespace: kube-system
data:
  Corefile: |
    .:53 {
        errors
        health {
            lameduck 5s
        }
        ready
        # added: answer one extra name with the address of a Service
        rewrite name db.legacy.internal db.shop.svc.cluster.local
        kubernetes cluster.local in-addr.arpa ip6.arpa {
            pods insecure
            fallthrough in-addr.arpa ip6.arpa
            ttl 30
        }
        prometheus :9153
        forward . /etc/resolv.conf
        cache 30
        loop
        reload
        loadbalance
    }
    # added: send one outside domain to a specific DNS server
    corp.example:53 {
        errors
        cache 30
        forward . 10.0.0.53
    }
```

Each line inside a block is a **plugin**:

- `kubernetes cluster.local ...` answers Service and Pod names for the cluster domain.
- `forward . /etc/resolv.conf` sends every other name to the node's DNS servers. Replace the path with an IP to use one upstream server.
- `cache 30` keeps answers for 30 seconds.
- `reload` notices a changed Corefile by itself.
- `rewrite name A B` answers queries for A as if B had been asked.
- A second block such as `corp.example:53 { ... }` handles one domain differently. This is called a stub domain.

## Change it safely

```bash
# 1. Back up
kubectl -n kube-system get configmap coredns -o yaml > coredns-backup.yaml

# 2. Edit (keep the indentation under "Corefile: |")
kubectl -n kube-system edit configmap coredns

# 3. Apply now instead of waiting up to two minutes for the reload
kubectl -n kube-system rollout restart deployment coredns
kubectl -n kube-system rollout status deployment coredns

# 4. Verify, and read the logs if Pods crash
kubectl run tmp --rm -it --restart=Never --image=busybox:1.36 -- nslookup kubernetes.default.svc.cluster.local
kubectl -n kube-system logs -l k8s-app=kube-dns --tail=20
```

A syntax error makes the restarted Pods crash, and then the whole cluster has no DNS. Restore with `kubectl replace -f coredns-backup.yaml --force` and restart again.

To give one Pod a fixed name-to-IP entry without touching cluster DNS, add `hostAliases` under its `spec`. The kubelet writes the lines into the Pod's `/etc/hosts`:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: with-alias
spec:
  hostAliases:
  - ip: "192.168.1.50"
    hostnames:
    - legacy-db.example.test
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "3600"]
```

## When names do not resolve

| Check | Command |
|---|---|
| Are the CoreDNS Pods Running and Ready? | `kubectl -n kube-system get pods -l k8s-app=kube-dns` |
| Does the Service have endpoints? | `kubectl -n kube-system get endpointslices -l k8s-app=kube-dns` |
| Does the Pod use the right server? | `kubectl exec <pod> -- cat /etc/resolv.conf` |
| Errors in the Corefile? | `kubectl -n kube-system logs -l k8s-app=kube-dns` |
| Is DNS blocked? | a NetworkPolicy with egress rules must allow port 53 UDP and TCP |
| Which queries arrive at all? | add a line `log` inside the `.:53 { }` block of the Corefile, then read the CoreDNS logs |
| Wrong `nameserver` in the Pod although CoreDNS is fine? | `clusterDNS` in `/var/lib/kubelet/config.yaml` on that node must be the ClusterIP of `kube-dns`; restart the kubelet after a change |

## Exam traps

- The Deployment is `coredns`, but the Service and the Pod label are `kube-dns`.
- A short Service name from another namespace fails. Add the namespace.
- Editing the Corefile with tabs or broken indentation. The ConfigMap saves fine and CoreDNS fails later.
- Testing right after an edit without a restart and concluding the change is wrong.
- Scaling CoreDNS to 0 "to restart it" and forgetting to scale back.

## Find it in the docs

- [DNS for Services and Pods](https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/)
- [Customizing DNS Service](https://kubernetes.io/docs/tasks/administer-cluster/dns-custom-nameservers/)
- [Debugging DNS resolution](https://kubernetes.io/docs/tasks/administer-cluster/dns-debugging-resolution/)

## Try it

```bash
kubectl -n kube-system get deployment coredns
kubectl -n kube-system get service kube-dns
kubectl -n kube-system get configmap coredns -o jsonpath='{.data.Corefile}'

kubectl run tmp --rm -it --restart=Never --image=busybox:1.36 -- cat /etc/resolv.conf
kubectl run tmp --rm -it --restart=Never --image=busybox:1.36 -- nslookup kube-dns.kube-system.svc.cluster.local
```

Then do the tasks for this topic.
