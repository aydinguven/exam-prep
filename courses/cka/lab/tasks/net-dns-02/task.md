---
id: net-dns-02
title: Add a custom name to CoreDNS
domain: networking
competency: net-dns
host: cp1
minutes: 10
difficulty: 3
kind: build
snapshot: true
docs:
  - label: Customizing DNS Service
    url: https://kubernetes.io/docs/tasks/administer-cluster/dns-custom-nameservers/
  - label: Debugging DNS resolution
    url: https://kubernetes.io/docs/tasks/administer-cluster/dns-debugging-resolution/
---

## Task

An old application has the host name `db.legacy.internal` hard-coded. The database it needs is now the Service `db` in namespace `net-dns-02`.

1. Before you change anything, save the current CoreDNS ConfigMap as YAML to `/opt/cka/net-dns-02/coredns-backup.yaml` (the directory exists and is writable for you).
2. Change the CoreDNS configuration so that every Pod in the cluster that looks up `db.legacy.internal` receives the address of Service `db` in namespace `net-dns-02`.
3. Make sure the change is active and that normal cluster names, such as `kubernetes.default.svc.cluster.local`, still resolve.

Do not hard-code the Service's IP address in the configuration.

## Hints

### Hint

CoreDNS reads its configuration, the Corefile, from ConfigMap `coredns` in namespace `kube-system`. Each line inside the `.:53 { ... }` block switches on one plugin.

### Hint

The `rewrite` plugin answers a query for one name as if another name had been asked: `rewrite name <asked name> <real name>`. The real name here is the fully qualified name of the Service. Put the line inside the `.:53` block, with the same indentation as the lines around it.

### Hint

CoreDNS picks up a changed ConfigMap by itself, but that can take two minutes. `kubectl -n kube-system rollout restart deployment coredns` applies it at once. If the new Pods crash, read `kubectl -n kube-system logs -l k8s-app=kube-dns` and compare with your backup.

## Checks

- coredns-backup.yaml holds a copy of the CoreDNS ConfigMap
- Deployment coredns is fully rolled out and available
- A Pod resolves db.legacy.internal to the ClusterIP of Service db
- A Pod still resolves kubernetes.default.svc.cluster.local

## Solution

```bash
k -n kube-system get configmap coredns -o yaml > /opt/cka/net-dns-02/coredns-backup.yaml
k -n kube-system edit configmap coredns
```

Add one line inside the `.:53` block, for example directly above the `kubernetes` line:

```text
        ready
        rewrite name db.legacy.internal db.net-dns-02.svc.cluster.local
        kubernetes cluster.local in-addr.arpa ip6.arpa {
```

```bash
k -n kube-system rollout restart deployment coredns
k -n kube-system rollout status deployment coredns
k -n kube-system get pods -l k8s-app=kube-dns

k run tmp --rm -it --restart=Never --image=busybox:1.36 -- nslookup db.legacy.internal
k run tmp --rm -it --restart=Never --image=busybox:1.36 -- nslookup kubernetes.default.svc.cluster.local
k -n net-dns-02 get svc db          # same address as the first lookup
```

Why it works: the `rewrite` plugin changes the question before the `kubernetes` plugin sees it, so CoreDNS looks up the Service name and returns its current ClusterIP under the old name. Nothing is hard-coded, so the answer stays right if the Service is recreated. The restart makes both CoreDNS Pods load the new Corefile immediately. Keeping a backup matters because a typo in the Corefile stops the restarted Pods from starting, and then no name in the cluster resolves. In that case run `kubectl replace --force -f /opt/cka/net-dns-02/coredns-backup.yaml` and restart the Deployment again.
