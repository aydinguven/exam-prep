---
id: arch-lifecycle-02
title: Restore etcd from a snapshot
domain: architecture
competency: arch-lifecycle
host: cp1
minutes: 15
difficulty: 3
kind: build
snapshot: true
docs:
  - label: Operating etcd clusters for Kubernetes
    url: https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/
---

## Task

A bad change was made to the cluster after last night's backup. In namespace `arch-lifecycle-02`, the ConfigMap `release-notes` was overwritten and a ConfigMap named `mistake` was created. You are asked to bring the whole cluster back to the state of the backup.

The backup is an etcd snapshot on `cp1`: `/opt/cka/arch-lifecycle-02/etcd-backup.db`.

1. Restore the snapshot into the **new** data directory `/var/lib/etcd-restore` on `cp1`.
2. Make the etcd static Pod use `/var/lib/etcd-restore` as its data directory.

When you finish, the API server must answer again, the ConfigMap `release-notes` must hold `version=stable`, and the ConfigMap `mistake` must be gone.

Take a Proxmox snapshot of `cp1` before you start. This task changes etcd, and a wrong step can leave the cluster without a working control plane.

## Hints

### Hint

Two tools, two jobs. `etcdctl` talks to a running etcd (that is how the backup was made). `etcdutl` works on files, and restoring is a file operation: it does not need the endpoint or any certificates.

### Hint

`sudo etcdutl --data-dir /var/lib/etcd-restore snapshot restore <file>` creates the new directory. The running etcd does not notice; it keeps using `/var/lib/etcd` until you tell it otherwise.

### Hint

etcd runs as a static Pod from `/etc/kubernetes/manifests/etcd.yaml`. Its data directory is a `hostPath` volume named `etcd-data`. Change that volume's `path` and the kubelet restarts etcd by itself.

### Hint

Expect `kubectl` to fail for a minute or two while etcd and the API server restart. Watch with `sudo crictl ps | grep -E 'etcd|apiserver'`. If the old data still shows afterwards, `sudo systemctl restart kubelet`.

## Checks

- The API server answers
- The running etcd container mounts /var/lib/etcd-restore
- /var/lib/etcd-restore holds an etcd member directory
- ConfigMap release-notes has version=stable again
- ConfigMap mistake no longer exists

## Solution

```bash
# 1. Restore the file into a new directory (offline, no certificates needed)
sudo etcdutl --data-dir /var/lib/etcd-restore snapshot restore /opt/cka/arch-lifecycle-02/etcd-backup.db
sudo ls /var/lib/etcd-restore            # member

# 2. Point the static Pod at it. Keep the backup copy OUTSIDE the manifests directory.
sudo cp /etc/kubernetes/manifests/etcd.yaml /root/etcd.yaml.bak
sudo vim /etc/kubernetes/manifests/etcd.yaml
```

Change only the host path of the `etcd-data` volume, near the end of the file:

```yaml
  volumes:
  - hostPath:
      path: /etc/kubernetes/pki/etcd
      type: DirectoryOrCreate
    name: etcd-certs
  - hostPath:
      path: /var/lib/etcd-restore      # was /var/lib/etcd
      type: DirectoryOrCreate
    name: etcd-data
```

```bash
# 3. Wait for etcd and the API server to come back
sudo crictl ps | grep -E 'etcd|kube-apiserver'
kubectl get nodes                        # retry until it answers

# 4. Make the other components forget what they cached before the restore
sudo systemctl restart kubelet

kubectl -n arch-lifecycle-02 get cm
kubectl -n arch-lifecycle-02 get cm release-notes -o jsonpath='{.data.version}'   # stable
```

Why it works: `etcdutl snapshot restore` builds a fresh etcd data directory from the snapshot file. Restoring to a new directory leaves the old data untouched, so you can go back. The etcd container still sees its data at `/var/lib/etcd` inside the container; only the host directory behind that mount changes, which is why the `--data-dir` flag in the manifest can stay as it is. The kubelet watches the manifests directory and restarts the Pod as soon as the file changes. The API server reconnects by itself and now serves the old state: everything created after the backup is gone and everything changed is back. A copy of the manifest left inside `/etc/kubernetes/manifests` would be started by the kubelet as a second etcd Pod, so never keep backups there. The docs also recommend restarting the kubelet, scheduler and controller manager after a restore so they do not act on stale data.
