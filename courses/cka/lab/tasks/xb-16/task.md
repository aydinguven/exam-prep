---
id: xb-16
title: Prove that cluster DNS resolves a Service
domain: networking
competency: net-dns
host: cp1
minutes: 5
difficulty: 1
kind: build
snapshot: false
docs:
  - label: DNS for Services and Pods
    url: https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/
  - label: Debugging DNS resolution
    url: https://kubernetes.io/docs/tasks/administer-cluster/dns-debugging-resolution/
  - label: Customizing DNS Service
    url: https://kubernetes.io/docs/tasks/administer-cluster/dns-custom-nameservers/
---

## Task

Service `ledger` exists in namespace `xb-16`. Document how cluster DNS handles it. Do not modify CoreDNS or its configuration.

1. From a temporary Pod with image `busybox:1.36`, look up the fully qualified DNS name of Service `ledger` with `nslookup` and save the output to `/opt/cka/xb-16/lookup.txt`.
2. Write the cluster IP of the Service through which Pods reach the cluster DNS server to `/opt/cka/xb-16/dns-ip.txt`.
3. CoreDNS hands names outside the cluster domain to an upstream. Write that upstream exactly as it is configured (the value after `forward .` in the CoreDNS configuration) to `/opt/cka/xb-16/forward.txt`.

## Hints

### Hint

A Service's full name is `<service>.<namespace>.svc.cluster.local`. `kubectl run tmp --rm -i --restart=Never --image=busybox:1.36 -- nslookup <name>` prints the answer in your terminal, so a `>` redirect on `cp1` captures it. Use `-i` without `-t` when redirecting.

### Hint

CoreDNS runs as a Deployment in `kube-system`, behind a Service that still carries the old name `kube-dns`. Every Pod has that Service's cluster IP in `/etc/resolv.conf`.

### Hint

The CoreDNS configuration (the "Corefile") is in the ConfigMap `coredns` in `kube-system`: `kubectl -n kube-system get cm coredns -o yaml`. Read it, do not edit it.

## Checks

- File lookup.txt shows ledger.xb-16.svc.cluster.local resolving to the ClusterIP of Service ledger
- File dns-ip.txt holds the ClusterIP of the cluster DNS Service
- File forward.txt holds the upstream CoreDNS forwards other names to
- The CoreDNS configuration is untouched and CoreDNS is available

## Solution

```bash
k run tmp --rm -i --restart=Never --image=busybox:1.36 -- nslookup ledger.xb-16.svc.cluster.local > /opt/cka/xb-16/lookup.txt
cat /opt/cka/xb-16/lookup.txt
# Server:    10.96.0.10
# Name:      ledger.xb-16.svc.cluster.local
# Address:   10.x.x.x
k -n xb-16 get svc ledger                       # same address as in the file

k -n kube-system get svc kube-dns -o jsonpath='{.spec.clusterIP}' > /opt/cka/xb-16/dns-ip.txt

k -n kube-system get cm coredns -o yaml | grep forward
#         forward . /etc/resolv.conf {
echo /etc/resolv.conf > /opt/cka/xb-16/forward.txt
```

Why it works: CoreDNS watches the API and answers for every Service under `<service>.<namespace>.svc.cluster.local` with the Service's cluster IP. Pods find CoreDNS through the Service `kube-dns` in `kube-system`; the kubelet writes that Service's cluster IP into each Pod's `/etc/resolv.conf`, which is why the `Server:` line of the lookup shows the same address as `dns-ip.txt`. Names that do not end in the cluster domain are passed on by the `forward` plugin of the Corefile; `/etc/resolv.conf` there means "the DNS servers of the node CoreDNS runs on". The temporary Pod is removed again by `--rm`, and its output still reaches the file because the redirect happens in your shell on `cp1`.
