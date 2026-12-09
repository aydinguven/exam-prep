---
id: stor-pvc-02
title: A claim that stays Pending
domain: storage
competency: stor-pvc
host: cp1
minutes: 8
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Persistent volumes
    url: https://kubernetes.io/docs/concepts/storage/persistent-volumes/
---

## Task

In namespace `stor-pvc-02` the PersistentVolumeClaim `logs` has been `Pending` since it was created. It was meant to use the PersistentVolume `stor-pvc-02-pv`.

Find out why the two do not bind and fix it, so that `logs` is `Bound` to `stor-pvc-02-pv`.

Rules:

- Do not modify, delete or recreate the PersistentVolume.
- The claim keeps its name, its namespace and its requested size of `1Gi`.

## Hints

### Hint

`kubectl -n stor-pvc-02 describe pvc logs` shows the event `no persistent volumes available for this claim`. That means: no volume fits. Put the two side by side with `kubectl get pv stor-pvc-02-pv` and `kubectl -n stor-pvc-02 get pvc logs` and compare capacity, access modes and storage class.

### Hint

The volume offers `RWO`. The claim asks for `RWX`. A claim only binds to a volume whose access modes include every mode the claim asks for.

### Hint

Almost everything in a claim's `spec` is immutable, so `kubectl edit` will refuse the change. Save the claim to a file, delete it, correct the access mode in the file and create it again. Keep `storageClassName: ""` as it is.

## Checks

- PVC logs is Bound to PV stor-pvc-02-pv
- The bound PVC logs still requests 1Gi
- PV stor-pvc-02-pv is Bound, is the original object and still has 2Gi and only ReadWriteOnce

## Solution

```bash
k -n stor-pvc-02 describe pvc logs | tail -4
k get pv stor-pvc-02-pv                   # 2Gi  RWO  Available, no class
k -n stor-pvc-02 get pvc logs             # Pending, wants RWX

k -n stor-pvc-02 get pvc logs -o yaml > pvc.yaml
k -n stor-pvc-02 delete pvc logs
vim pvc.yaml                              # ReadWriteMany -> ReadWriteOnce, remove status and metadata clutter
k apply -f pvc.yaml
k -n stor-pvc-02 get pvc logs
```

The corrected claim:

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: logs
  namespace: stor-pvc-02
spec:
  storageClassName: ""
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
```

Why it works: binding needs a volume that matches the claim in three ways: the same storage class (here both have none; `storageClassName: ""` on the claim means "only volumes without a class"), a capacity of at least the requested size, and access modes that include those requested. The volume only offers `ReadWriteOnce`, the claim wanted `ReadWriteMany`, so nothing fit and the claim waited. Access modes of an existing claim cannot be edited, which is why it has to be deleted and created again. Deleting a `Pending` claim is harmless because it holds no data.
