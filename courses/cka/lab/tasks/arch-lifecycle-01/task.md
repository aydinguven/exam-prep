---
id: arch-lifecycle-01
title: Back up etcd to a snapshot file
domain: architecture
competency: arch-lifecycle
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Operating etcd clusters for Kubernetes
    url: https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/
---

## Task

Before maintenance on the control plane, take a backup of the cluster's etcd database.

On `cp1`, save a snapshot of the running etcd to `/opt/cka/arch-lifecycle-01/etcd-snapshot.db`.

etcd listens on `https://127.0.0.1:2379` and only accepts clients that present a certificate. The CA certificate, a certificate and its key are in `/etc/kubernetes/pki/etcd/`.

## Hints

### Hint

The tool is `etcdctl`, and the subcommand is `snapshot save <file>`. Search the docs for "etcd backup" and copy the command from "Snapshot using etcdctl options".

### Hint

You need four connection flags: `--endpoints`, `--cacert`, `--cert` and `--key`. If you forget which files to use, the etcd static Pod uses the same ones: `sudo grep -E 'cert|key|trusted' /etc/kubernetes/manifests/etcd.yaml`.

### Hint

The key file is readable by root only, so run etcdctl with `sudo`. Verify the result with `sudo etcdutl snapshot status <file> --write-out=table`.

## Checks

- /opt/cka/arch-lifecycle-01/etcd-snapshot.db exists and is not empty
- etcdutl snapshot status accepts the file as a valid snapshot
- The snapshot was taken after the task was set up

## Solution

```bash
sudo etcdctl --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  snapshot save /opt/cka/arch-lifecycle-01/etcd-snapshot.db

sudo etcdutl snapshot status /opt/cka/arch-lifecycle-01/etcd-snapshot.db --write-out=table
```

Why it works: every object in the cluster is stored in etcd, so one consistent copy of etcd is a backup of the whole cluster state. `snapshot save` asks the running server for that copy over its client port, which is why it needs the endpoint and TLS credentials: `--cacert` to verify the server, `--cert` and `--key` to prove who you are. The server certificate is also valid as a client certificate, so `server.crt` and `server.key` work. `etcdutl snapshot status` reads the file offline and prints its hash, revision and number of keys; it fails on a file that is not a complete snapshot.
