---
id: stor-pvc-03
title: Re-use a Released volume and its data
domain: storage
competency: stor-pvc
host: cp1
minutes: 10
difficulty: 3
kind: build
snapshot: false
docs:
  - label: Persistent volumes
    url: https://kubernetes.io/docs/concepts/storage/persistent-volumes/
  - label: Change the reclaim policy of a PersistentVolume
    url: https://kubernetes.io/docs/tasks/administer-cluster/change-pv-reclaim-policy/
---

## Task

The PersistentVolume `stor-pvc-03-pv` holds order data. The claim that used it was deleted, and the volume is now `Released`. A new claim cannot bind to it in this state.

1. Without deleting the PersistentVolume, make it available for a new claim.
2. In namespace `stor-pvc-03` create a PersistentVolumeClaim named `orders` (`1Gi`, `ReadWriteOnce`, storage class name `stor-pvc-03-manual`) that binds to `stor-pvc-03-pv`.
3. In the same namespace create a Pod named `reader` with image `busybox:1.36` and the command `sleep 3600` that mounts the claim at `/restore`.

The old file must be readable in the Pod as `/restore/data.txt`. The volume's reclaim policy must stay `Retain`.

## Hints

### Hint

`kubectl get pv stor-pvc-03-pv` shows STATUS `Released` and, in the CLAIM column, the claim that no longer exists. `kubectl get pv stor-pvc-03-pv -o yaml` shows where that reference is stored: `spec.claimRef`.

### Hint

A `Released` volume becomes `Available` again as soon as `spec.claimRef` is removed. Use `kubectl edit pv` and delete the whole `claimRef` block, or a `kubectl patch` that sets it to `null`.

### Hint

After that it is an ordinary static binding: the claim needs the same `storageClassName`, `ReadWriteOnce` and a request of at most `1Gi`. The Pod uses the claim through a `persistentVolumeClaim` volume.

## Checks

- PVC orders is Bound to PV stor-pvc-03-pv
- PV stor-pvc-03-pv is Bound, is the original object and still has the reclaim policy Retain
- Pod reader is Running
- Pod reader can read the old data in /restore/data.txt

## Solution

```bash
k get pv stor-pvc-03-pv                    # Released, CLAIM stor-pvc-03/orders-old
k patch pv stor-pvc-03-pv -p '{"spec":{"claimRef":null}}'
k get pv stor-pvc-03-pv                    # Available
vim restore.yaml
```

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: orders
  namespace: stor-pvc-03
spec:
  storageClassName: stor-pvc-03-manual
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
---
apiVersion: v1
kind: Pod
metadata:
  name: reader
  namespace: stor-pvc-03
spec:
  containers:
  - name: reader
    image: busybox:1.36
    command: ["sleep", "3600"]
    volumeMounts:
    - name: orders
      mountPath: /restore
  volumes:
  - name: orders
    persistentVolumeClaim:
      claimName: orders
```

```bash
k apply -f restore.yaml
k -n stor-pvc-03 get pvc,pod -o wide
k -n stor-pvc-03 exec reader -- cat /restore/data.txt
```

Why it works: with the reclaim policy `Retain`, deleting a claim keeps the volume and its data, but the volume stays tied to the old claim through `spec.claimRef` (which contains that claim's UID). Kubernetes will not hand it to anyone else, because the data might be private; it shows `Released`. Removing `claimRef` is the administrator saying "this volume may be claimed again", and the status returns to `Available`. From there the normal matching rules apply. The Pod is scheduled to `w1` on its own, because this volume has a `nodeAffinity` that says the data lives on `w1`.
