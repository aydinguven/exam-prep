---
id: des-volumes-04
title: Create a volume by hand, claim it and mount it
domain: design
competency: des-volumes
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Configure a Pod to use a PersistentVolume for storage
    url: https://kubernetes.io/docs/tutorials/configuration/configure-persistent-volume-storage/
  - label: Persistent Volumes
    url: https://kubernetes.io/docs/concepts/storage/persistent-volumes/
---

## Task

No StorageClass may provision the storage for this application. Create all three objects yourself.

1. A PersistentVolume named `des-volumes-04-pv`: capacity `1Gi`, access mode `ReadWriteOnce`, `storageClassName` `des-volumes-04-manual`, reclaim policy `Retain`, backed by the node directory `/var/tmp/des-volumes-04` as a `hostPath` volume of type `DirectoryOrCreate`.
2. A PersistentVolumeClaim named `archive` in namespace `des-volumes-04` that binds to that volume: the same `storageClassName`, access mode `ReadWriteOnce`, a request of `500Mi`.
3. A Pod named `archiver` in namespace `des-volumes-04` with image `busybox:1.36` that runs `sleep 3600` and mounts the claim at `/archive`.

## Hints

### Hint

A PersistentVolume is cluster-wide and has no namespace. The claim and the Pod are in the namespace. No command creates a PV or a PVC: copy the examples from the docs tutorial "Configure a Pod to use a PersistentVolume for storage".

### Hint

A claim binds to a volume with the same `storageClassName` that offers the access mode and is at least as large as the request. `des-volumes-04-manual` is only a name to match on. No StorageClass object with that name is needed.

### Hint

Generate the Pod with `kubectl -n des-volumes-04 run archiver --image=busybox:1.36 --dry-run=client -o yaml -- sleep 3600`, then add a volume of the kind `persistentVolumeClaim` with `claimName: archive` and a `volumeMounts` entry. Check with `kubectl get pv` and `kubectl -n des-volumes-04 get pvc`.

## Checks

- PersistentVolume des-volumes-04-pv offers 1Gi, ReadWriteOnce, class des-volumes-04-manual and reclaim policy Retain
- PersistentVolume des-volumes-04-pv is a hostPath volume on /var/tmp/des-volumes-04
- PVC archive requests 500Mi with access mode ReadWriteOnce
- PVC archive is Bound to PersistentVolume des-volumes-04-pv
- Pod archiver is Running with image busybox:1.36
- Pod archiver mounts the claim archive at /archive

## Solution

```yaml
apiVersion: v1
kind: PersistentVolume
metadata:
  name: des-volumes-04-pv
spec:
  storageClassName: des-volumes-04-manual
  capacity:
    storage: 1Gi
  accessModes:
  - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain
  hostPath:
    path: /var/tmp/des-volumes-04
    type: DirectoryOrCreate
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: archive
  namespace: des-volumes-04
spec:
  storageClassName: des-volumes-04-manual
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 500Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: archiver
  namespace: des-volumes-04
spec:
  volumes:
  - name: store
    persistentVolumeClaim:
      claimName: archive
  containers:
  - name: archiver
    image: busybox:1.36
    command: ["sleep", "3600"]
    volumeMounts:
    - name: store
      mountPath: /archive
```

```bash
k apply -f archive.yaml
k get pv des-volumes-04-pv                 # STATUS Bound, CLAIM des-volumes-04/archive
k -n des-volumes-04 get pvc,pod
```

Why it works: the claim asks for a volume of the class `des-volumes-04-manual` with `ReadWriteOnce` and at least `500Mi`. The volume you created has that class, offers that mode and is large enough, so the control plane binds the two, and the claim then shows the full `1Gi`. No provisioner is involved, because a volume that fits already exists. The Pod names only the claim. With `Retain`, the volume and its data stay when the claim is deleted, and the volume then shows `Released`.
