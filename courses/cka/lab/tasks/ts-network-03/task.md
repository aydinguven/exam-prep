---
id: ts-network-03
title: Service names stopped resolving
domain: troubleshooting
competency: ts-network
host: cp1
minutes: 12
difficulty: 3
kind: troubleshoot
snapshot: true
docs:
  - label: Debugging DNS resolution
    url: https://kubernetes.io/docs/tasks/administer-cluster/dns-debugging-resolution/
  - label: Customizing DNS Service
    url: https://kubernetes.io/docs/tasks/administer-cluster/dns-custom-nameservers/
  - label: DNS for Services and Pods
    url: https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/
---

## Task

Since a recent change to the cluster, Pods can no longer look up Service names. For example, in namespace `ts-network-03` the Service `web` exists and its Pod is healthy, but a client Pod gets `bad address 'web'`.

Find the cause and repair cluster DNS so that:

- all replicas of the cluster DNS Deployment are Ready, and
- a Pod in namespace `ts-network-03` can reach `http://web` and `http://web.ts-network-03.svc.cluster.local`.

Nothing is wrong inside namespace `ts-network-03` itself.

## Hints

### Hint

First prove it is DNS and not the Service: from a throwaway Pod, `wget` the Service's ClusterIP (works) and then its name (fails). Name lookups inside the cluster are answered by CoreDNS, which runs as Deployment `coredns` in `kube-system`, behind the Service `kube-dns`.

### Hint

`kubectl -n kube-system get pods -l k8s-app=kube-dns` shows the state of the CoreDNS Pods. They are ordinary Pods, so `kubectl -n kube-system logs <pod>` (add `--previous` if needed) tells you why they will not start. The message names a file and a line.

### Hint

CoreDNS reads its configuration, the Corefile, from ConfigMap `coredns` in `kube-system`. One plugin name in it is misspelled: the line must start with `kubernetes cluster.local`. Fix it with `kubectl -n kube-system edit configmap coredns`, then `kubectl -n kube-system rollout restart deployment coredns` so new Pods start right away with the corrected file.

## Checks

- Every CoreDNS replica is Ready
- The Corefile in ConfigMap coredns uses the kubernetes plugin for cluster.local
- A client Pod in ts-network-03 reaches Service web by its short name and by its full DNS name

## Solution

```bash
# 1. Is it DNS? The IP works, the name does not.
k -n ts-network-03 get service web                # note the CLUSTER-IP
k -n ts-network-03 run tmp --rm -it --restart=Never --image=busybox:1.36 -- sh
#   wget -qO- -T 3 <cluster-ip>     -> nginx welcome page
#   wget -qO- -T 3 http://web       -> bad address 'web'
#   cat /etc/resolv.conf            -> nameserver 10.96.0.10 (the kube-dns Service)
#   exit

# 2. Is CoreDNS healthy?
k -n kube-system get pods -l k8s-app=kube-dns     # CrashLoopBackOff
k -n kube-system logs -l k8s-app=kube-dns --tail=5
#   /etc/coredns/Corefile:... - Error during parsing: Unknown directive 'kubernets'

# 3. Fix the Corefile
k -n kube-system edit configmap coredns           # change "kubernets cluster.local" to "kubernetes cluster.local"
k -n kube-system rollout restart deployment coredns
k -n kube-system rollout status deployment coredns

# 4. Test
k -n ts-network-03 run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://web
```

Why it works: every Pod's `/etc/resolv.conf` points at the ClusterIP of Service `kube-dns`, and the CoreDNS Pods behind it answer for `cluster.local` using the `kubernetes` plugin. CoreDNS loads its Corefile from the `coredns` ConfigMap at start. With a misspelled plugin name the file does not parse, the process exits, and the Pods go into `CrashLoopBackOff`; with no ready CoreDNS Pod, the `kube-dns` Service has no endpoints and every lookup fails, while traffic to IP addresses keeps working. Correcting the ConfigMap fixes the file; `rollout restart` replaces the Pods at once instead of waiting for the crash back-off timer and the ConfigMap volume refresh.
