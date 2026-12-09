---
id: xa-06
title: Take an etcd snapshot
domain: architecture
competency: arch-lifecycle
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Operating etcd clusters for Kubernetes (backup)
    url: https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/#backing-up-an-etcd-cluster
---

## Task

Before maintenance on the control plane you need a backup of the cluster state.

1. Save a snapshot of the etcd instance running on `cp1` to `/opt/cka/xa-06/etcd-snapshot.db`.
2. Write the status of that snapshot file, in table format, to `/opt/cka/xa-06/status.txt`.

etcd listens on `https://127.0.0.1:2379` and requires client certificates. `etcdctl` and `etcdutl` are installed on `cp1`.

The snapshot must be taken now, from the running cluster. Do not restore anything and do not change the etcd Pod.

## Hints

### Hint

etcd runs as a static Pod. Its manifest `/etc/kubernetes/manifests/etcd.yaml` (or `kubectl -n kube-system describe pod etcd-cp1`) shows the paths of the CA certificate, the server certificate and the key.

### Hint

`etcdctl` needs `--endpoints`, `--cacert`, `--cert` and `--key` before the subcommand `snapshot save <file>`. The certificate files are readable by root only, so use `sudo`.

### Hint

`etcdutl --write-out=table snapshot status <file>` reads the file directly, no certificates needed. Redirect its output into the status file.

## Checks

- Snapshot file /opt/cka/xa-06/etcd-snapshot.db exists and is not empty
- etcdutl accepts the file as a valid snapshot
- The snapshot was taken from this cluster after the exam setup
- /opt/cka/xa-06/status.txt holds the snapshot status table

## Solution

```bash
sudo grep -E 'cert-file|key-file|trusted-ca-file|listen-client' /etc/kubernetes/manifests/etcd.yaml

sudo ETCDCTL_API=3 etcdctl --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  snapshot save /opt/cka/xa-06/etcd-snapshot.db

sudo etcdutl --write-out=table snapshot status /opt/cka/xa-06/etcd-snapshot.db > /opt/cka/xa-06/status.txt
cat /opt/cka/xa-06/status.txt
```

Why it works: every object in the cluster is stored in etcd, so one consistent snapshot of etcd is a backup of the whole cluster state. `etcdctl` talks to the running server over its client port, and the server only accepts clients that present a certificate signed by the etcd CA, which is why the three certificate flags are needed. `etcdutl` works on files instead of on a server; `snapshot status` prints the hash, revision, key count and size, which is a quick integrity test of the backup. The redirect `>` is done by your own shell, which may write to `/opt/cka/xa-06` without `sudo`.
