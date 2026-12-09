---
id: ma-17
title: A claim on local-path and a Pod that mounts it
domain: design
competency: des-volumes
host: cp1
minutes: 6
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Persistent Volumes (PersistentVolumeClaims)
    url: https://kubernetes.io/docs/concepts/storage/persistent-volumes/#persistentvolumeclaims
  - label: Claims as volumes
    url: https://kubernetes.io/docs/concepts/storage/persistent-volumes/#claims-as-volumes
  - label: Storage Classes
    url: https://kubernetes.io/docs/concepts/storage/storage-classes/
---

## Task

In namespace `ma-17`:

1. Create a PersistentVolumeClaim named `invoice-data` that requests `2Gi` (write it exactly like that) with access mode `ReadWriteOnce` from the StorageClass `local-path`.
2. Create a Pod named `invoices`, image `busybox:1.36`, command `sleep 3600`, that mounts the claim `invoice-data` at `/srv/invoices`.

When you finish, the claim must be `Bound` and the Pod must be running.

## Hints

### Hint

There is no `kubectl create` command for a claim: copy the PersistentVolumeClaim example from the Persistent Volumes page and change it. `kubectl get storageclass` shows that `local-path` is not the default class, so the claim must name it.

### Hint

A claim on `local-path` stays `Pending` until a Pod that uses it is scheduled. That is the binding mode `WaitForFirstConsumer`, not an error.

### Hint

Generate the Pod with `kubectl run invoices --image=busybox:1.36 --dry-run=client -o yaml --command -- sleep 3600`, then add a volume with `persistentVolumeClaim.claimName: invoice-data` under `spec.volumes` and a `volumeMounts` entry with `mountPath: /srv/invoices` in the container.

## Checks

- PVC invoice-data asks StorageClass local-path for 2Gi with access mode ReadWriteOnce
- PVC invoice-data is Bound
- Pod invoices is Running with image busybox:1.36
- Pod invoices mounts the claim invoice-data at /srv/invoices
- Inside Pod invoices, /srv/invoices is a mounted volume that can be written to

## Solution

```bash
k get storageclass                   # local-path, WaitForFirstConsumer, not (default)
k -n ma-17 run invoices --image=busybox:1.36 --dry-run=client -o yaml --command -- sleep 3600 > invoices.yaml
vim invoices.yaml
```

Add the claim in front of the Pod and the volume to the Pod:

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: invoice-data
  namespace: ma-17
spec:
  storageClassName: local-path
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 2Gi
---
apiVersion: v1
kind: Pod
metadata:
  name: invoices
  namespace: ma-17
spec:
  volumes:
  - name: data
    persistentVolumeClaim:
      claimName: invoice-data
  containers:
  - name: invoices
    image: busybox:1.36
    command: ["sleep", "3600"]
    volumeMounts:
    - name: data
      mountPath: /srv/invoices
```

```bash
k apply -f invoices.yaml
k -n ma-17 get pvc,pod                                   # Bound, Running
k -n ma-17 exec invoices -- sh -c 'df -h /srv/invoices; touch /srv/invoices/ok && ls /srv/invoices'
```

Why it works: the claim asks for storage by size, access mode and class. Because no class in this cluster is the default, a claim without `storageClassName` would never be served. The `local-path` provisioner creates a PersistentVolume for the claim, but only after the scheduler has put a Pod that uses the claim on a node (`WaitForFirstConsumer`), so that the volume is created on that node. The Pod refers to the claim by name in `spec.volumes`, and the container mounts that volume at the path it needs. From then on the claim stays `Bound` to its volume, and what the Pod writes there outlives the Pod.
