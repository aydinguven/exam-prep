---
id: stor-volumes-02
title: Create a hostPath PersistentVolume
domain: storage
competency: stor-volumes
host: cp1
minutes: 5
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Persistent volumes
    url: https://kubernetes.io/docs/concepts/storage/persistent-volumes/
  - label: Configure a Pod to use a PersistentVolume for storage
    url: https://kubernetes.io/docs/tutorials/configuration/configure-persistent-volume-storage/
---

## Task

Create a PersistentVolume named `stor-volumes-02-pv` with these properties:

- capacity `2Gi`
- access mode `ReadWriteOnce` (and no other)
- volume mode `Filesystem`
- when its claim is deleted, the volume and its data must be kept for an administrator to deal with
- storage class name `stor-volumes-02-manual`
- backed by the directory `/srv/cka/stor-volumes-02` on the node

Do not create a claim for it.

## Hints

### Hint

There is no `kubectl create pv`. Copy the PersistentVolume example from the docs page "Configure a Pod to use a PersistentVolume for storage" and change the values.

### Hint

"Kept for an administrator" is the reclaim policy `Retain`, field `persistentVolumeReclaimPolicy`. A PersistentVolume is cluster-scoped: it has no namespace.

### Hint

The node directory goes under `hostPath.path`. After `kubectl apply`, `kubectl get pv` must show STATUS `Available`, RECLAIM POLICY `Retain` and ACCESS MODES `RWO`.

## Checks

- PersistentVolume stor-volumes-02-pv has capacity 2Gi
- Its only access mode is ReadWriteOnce
- Its volume mode is Filesystem
- Its reclaim policy is Retain
- Its storage class name is stor-volumes-02-manual
- It is a hostPath volume at /srv/cka/stor-volumes-02
- It is Available

## Solution

```bash
vim pv.yaml
```

```yaml
apiVersion: v1
kind: PersistentVolume
metadata:
  name: stor-volumes-02-pv
spec:
  capacity:
    storage: 2Gi
  accessModes:
  - ReadWriteOnce
  volumeMode: Filesystem
  persistentVolumeReclaimPolicy: Retain
  storageClassName: stor-volumes-02-manual
  hostPath:
    path: /srv/cka/stor-volumes-02
```

```bash
k apply -f pv.yaml
k get pv stor-volumes-02-pv
```

Why it works: a PersistentVolume is the cluster's record of one piece of real storage: how big it is, how it may be mounted and where it lives. `Retain` means that deleting the claim leaves the PV (as `Released`) and its data untouched, which is also the default for PVs written by hand. `volumeMode: Filesystem` is the default too, but stating it costs nothing. The `storageClassName` is just a text label here: a claim must ask for the same name to bind, and no StorageClass object with that name needs to exist. The directory itself is only created or used once a Pod mounts the volume on some node.
