---
id: net-dns-01
title: Resolve a Service name and record the answer
domain: networking
competency: net-dns
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: DNS for Services and Pods
    url: https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/
  - label: Debugging DNS resolution
    url: https://kubernetes.io/docs/tasks/administer-cluster/dns-debugging-resolution/
---

## Task

Namespace `net-dns-01` contains a Service named `backend`. The cluster domain is `cluster.local`.

Write the following files in `/opt/cka/net-dns-01/` (the directory exists and is writable for you):

1. `fqdn.txt`: the fully qualified DNS name of the Service, the form that resolves from any namespace.
2. `lookup.txt`: the output of an `nslookup` of that fully qualified name, run inside a temporary Pod with image `busybox:1.36`.
3. `ip.txt`: the IP address the name resolves to, and nothing else.
4. `dns-server.txt`: the IP address of the DNS server that Pods in this cluster are configured to use, and nothing else.

## Hints

### Hint

Service names follow a fixed pattern: service name, namespace, the literal `svc`, then the cluster domain, joined with dots.

### Hint

`kubectl run tmp --rm -i --restart=Never --image=busybox:1.36 -- nslookup <name>` prints the lookup. Redirect it with `> /opt/cka/net-dns-01/lookup.txt`. The first two lines of the output (`Server:` and `Address:`) show the DNS server the Pod used.

### Hint

The DNS server address is the ClusterIP of Service `kube-dns` in namespace `kube-system`. Every Pod has it in `/etc/resolv.conf`.

## Checks

- fqdn.txt holds the fully qualified DNS name of Service backend
- ip.txt holds the IP address the name resolves to
- dns-server.txt holds the IP address of the cluster DNS Service
- lookup.txt holds a lookup of the fully qualified name with its answer

## Solution

```bash
cd /opt/cka/net-dns-01
echo backend.net-dns-01.svc.cluster.local > fqdn.txt

k run tmp --rm -i --restart=Never --image=busybox:1.36 -- \
  nslookup backend.net-dns-01.svc.cluster.local > lookup.txt
cat lookup.txt

# The answer equals the ClusterIP of the Service
k -n net-dns-01 get svc backend -o jsonpath='{.spec.clusterIP}' > ip.txt

# The server Pods use is the kube-dns Service
k -n kube-system get svc kube-dns -o jsonpath='{.spec.clusterIP}' > dns-server.txt
cat ip.txt dns-server.txt
```

Why it works: CoreDNS creates a record `<service>.<namespace>.svc.cluster.local` for every Service, and for a normal Service it points at the ClusterIP. The test Pod runs in namespace `default`, which shows that the full name works across namespaces, where the short name `backend` would not. The kubelet configures every Pod with the ClusterIP of the `kube-dns` Service as its name server, which is what the `Server:` line in the lookup shows.
