---
id: arch-lifecycle
title: Manage the lifecycle of Kubernetes clusters
domain: architecture
competency: arch-lifecycle
order: 4
minutes: 30
---

## The idea

A cluster is not finished after `kubeadm init`. Four jobs come back for as long as it lives, and each is a classic exam task:

1. **Node maintenance**: empty a node before working on it, and bring it back.
2. **Upgrade** to the next Kubernetes version with kubeadm.
3. **Back up and restore etcd**, the database that holds every object.
4. **Renew certificates** before they expire.

All four have a fixed order of steps. Learn the order; the exact commands are in the docs you may open during the exam.

## Node maintenance

```bash
kubectl cordon w1                    # no new Pods; running ones stay
kubectl drain w1 --ignore-daemonsets --delete-emptydir-data   # cordon, then evict the Pods
# ... do the work on the node ...
kubectl uncordon w1                  # accept Pods again
```

`drain` refuses to continue for three reasons: DaemonSet Pods (add `--ignore-daemonsets`, they stay), Pods with `emptyDir` data (add `--delete-emptydir-data`), and Pods that no controller owns (add `--force`, they are deleted for good).

## Upgrading with kubeadm

You can go up one minor version at a time (1.36 to 1.37). The package repository has one URL per minor version, so first point apt at the new one on each node:

```bash
sudo sed -i 's/v1.36/v1.37/' /etc/apt/sources.list.d/kubernetes.list
sudo apt-get update
apt-cache madison kubeadm            # lists the patch versions, for example 1.37.3-1.1
```

**Control plane node**, in this order:

```bash
sudo apt-mark unhold kubeadm && \
sudo apt-get install -y kubeadm='1.37.3-*' && \
sudo apt-mark hold kubeadm

sudo kubeadm upgrade plan            # checks the cluster, shows what will change
sudo kubeadm upgrade apply v1.37.3   # upgrades the static Pods and add-ons

kubectl drain cp1 --ignore-daemonsets
sudo apt-mark unhold kubelet kubectl && \
sudo apt-get install -y kubelet='1.37.3-*' kubectl='1.37.3-*' && \
sudo apt-mark hold kubelet kubectl
sudo systemctl daemon-reload
sudo systemctl restart kubelet
kubectl uncordon cp1
```

**Worker node**: the same, with two differences. The kubeadm step is `sudo kubeadm upgrade node` (not `apply`), and `kubectl drain` and `uncordon` are typed on the control plane, because the worker has no admin kubeconfig.

```bash
# on the worker: upgrade kubeadm as above, then
sudo kubeadm upgrade node
# on cp1
kubectl drain w1 --ignore-daemonsets
# on the worker: upgrade kubelet and kubectl as above, daemon-reload, restart kubelet
# on cp1
kubectl uncordon w1
```

`kubectl get nodes` shows the **kubelet** version of each node. A node keeps showing the old version until its kubelet package is upgraded and restarted, even when the control plane Pods are already new.

## etcd backup

`etcdctl` talks to the running etcd. It needs the endpoint and three TLS files, all of which are in the etcd static Pod manifest if you forget them (`sudo grep -E 'listen-client|cert|key|trusted' /etc/kubernetes/manifests/etcd.yaml`).

```bash
sudo etcdctl --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  snapshot save /opt/backup/etcd.db

sudo etcdutl snapshot status /opt/backup/etcd.db --write-out=table
```

## etcd restore

Restoring is a file operation done with `etcdutl`; it needs no endpoint and no certificates. Restore into a **new** directory, then tell the etcd static Pod to use it.

```bash
sudo etcdutl --data-dir /var/lib/etcd-restore snapshot restore /opt/backup/etcd.db
sudo vim /etc/kubernetes/manifests/etcd.yaml
```

Change the host path of the `etcd-data` volume, nothing else:

```text
  volumes:
  - hostPath:
      path: /etc/kubernetes/pki/etcd
      type: DirectoryOrCreate
    name: etcd-certs
  - hostPath:
      path: /var/lib/etcd-restore     # was /var/lib/etcd
      type: DirectoryOrCreate
    name: etcd-data
```

The kubelet sees the file change and restarts etcd; the API server reconnects after a minute or two. Watch with `sudo crictl ps | grep etcd`, then `kubectl get nodes`. Afterwards `sudo systemctl restart kubelet` so nothing works from stale data. The cluster is now in the state of the snapshot: objects created later are gone.

Two notes from the docs page. It recommends restarting kube-scheduler and kube-controller-manager after a restore as well, so that they do not work from stale data: move each manifest out of `/etc/kubernetes/manifests`, wait until its container is gone, and move it back. And if the new directory is to stay, set `etcd.local.dataDir` in the `kubeadm-config` ConfigMap to it. Otherwise the next `kubeadm upgrade` writes an etcd manifest that points at the old directory.

| Tool | Works on | Used for |
|---|---|---|
| `etcdctl` | a running etcd, over the network | `snapshot save`, `member list`, `endpoint health` |
| `etcdutl` | files on disk | `snapshot status`, `snapshot restore` |

## Certificates

kubeadm's certificates in `/etc/kubernetes/pki` are valid for one year, the CAs for ten.

```bash
sudo kubeadm certs check-expiration        # table with EXPIRES and RESIDUAL TIME
sudo kubeadm certs renew apiserver         # one certificate
sudo kubeadm certs renew all               # all of them
```

After a renewal, restart the control plane static Pods so they load the new files: move the manifest out of `/etc/kubernetes/manifests`, wait about 20 seconds, move it back. `kubeadm upgrade` renews everything automatically. The kubelet's own client certificate rotates by itself (`/var/lib/kubelet/pki/kubelet-client-current.pem`).

## Exam traps

- Upgrading the kubelet before running `kubeadm upgrade`. kubeadm goes first, always.
- `kubeadm upgrade apply` on a worker. Workers use `kubeadm upgrade node`.
- Forgetting `uncordon`. The node stays `SchedulingDisabled` and the task fails.
- Using `etcdctl snapshot restore`. It is deprecated; the command is `etcdutl snapshot restore` with `--data-dir`.
- Restoring but not changing the manifest. etcd keeps running on the old directory and nothing changes.
- Leaving `etcd.yaml.bak` inside `/etc/kubernetes/manifests`. The kubelet runs it as a second Pod.
- Snapshot without `sudo`: the key file is readable by root only.

## Find it in the docs

- [Upgrading kubeadm clusters](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-upgrade/)
- [Upgrading Linux nodes](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/upgrading-linux-nodes/)
- [Operating etcd clusters for Kubernetes](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/)
- [Certificate management with kubeadm](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-certs/)
- [Safely drain a node](https://kubernetes.io/docs/tasks/administer-cluster/safely-drain-node/)

## Try it

Read-only, on `cp1`:

```bash
kubeadm version -o short
kubectl get nodes
cat /etc/apt/sources.list.d/kubernetes.list
apt-mark showhold
sudo kubeadm certs check-expiration
sudo grep -E 'data-dir|listen-client|cert-file|key-file|trusted-ca' /etc/kubernetes/manifests/etcd.yaml
sudo etcdctl --endpoints=https://127.0.0.1:2379 --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt --key=/etc/kubernetes/pki/etcd/server.key member list
```

Then do the tasks for this topic. Take a Proxmox snapshot before the restore and upgrade tasks.
