---
id: stor-sc-02
title: Dynamic provisioning with local-path
domain: storage
competency: stor-sc
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Dynamic volume provisioning
    url: https://kubernetes.io/docs/concepts/storage/dynamic-provisioning/
  - label: Storage classes
    url: https://kubernetes.io/docs/concepts/storage/storage-classes/
---

## Task

The cluster has a StorageClass named `local-path` that creates volumes on demand. No PersistentVolume has been prepared for you, and you must not create one by hand.

1. In namespace `stor-sc-02` create a PersistentVolumeClaim named `cache` that requests `1Gi` with access mode `ReadWriteOnce` from the class `local-path`.
2. In the same namespace create a Pod named `cache-pod` with image `busybox:1.36` and the command `sh -c "echo warm > /cache/state; sleep 3600"` that mounts the claim at `/cache`.

When you finish, the claim must be `Bound` and the Pod running.

## Hints

### Hint

`kubectl get sc local-path` shows the class. It is not the default class, so the claim has to name it in `storageClassName`.

### Hint

After you create the claim it stays `Pending`, and that is correct here. `kubectl describe pvc cache` says `waiting for first consumer to be created before binding`: the class uses `WaitForFirstConsumer`. Do not try to fix it; create the Pod.

### Hint

The Pod uses the claim through a volume of type `persistentVolumeClaim` with `claimName: cache`. Once the Pod is scheduled, the provisioner creates a PersistentVolume on that node and the claim turns `Bound`. This can take up to a minute the first time.

## Checks

- PVC cache requests 1Gi from StorageClass local-path
- PVC cache is Bound
- Its PersistentVolume was provisioned by rancher.io/local-path
- Pod cache-pod is Running
- File /cache/state in the Pod contains warm

## Solution

```bash
k get sc
vim cache.yaml
```

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: cache
  namespace: stor-sc-02
spec:
  storageClassName: local-path
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
---
apiVersion: v1
kind: Pod
metadata:
  name: cache-pod
  namespace: stor-sc-02
spec:
  containers:
  - name: cache
    image: busybox:1.36
    command: ["sh", "-c", "echo warm > /cache/state; sleep 3600"]
    volumeMounts:
    - name: cache
      mountPath: /cache
  volumes:
  - name: cache
    persistentVolumeClaim:
      claimName: cache
```

```bash
k apply -f cache.yaml
k -n stor-sc-02 get pvc,pod -w        # Pending -> Bound, Running; Ctrl-C to stop
k get pv
```

Why it works: with dynamic provisioning nobody writes a PersistentVolume. The claim names a StorageClass, the class names a provisioner, and the provisioner creates a matching volume and binds it. `local-path` volumes are directories on one node, so the class uses `volumeBindingMode: WaitForFirstConsumer`: the volume is only created after the scheduler has chosen a node for the first Pod that uses the claim, which guarantees the data and the Pod end up on the same node. That is why the claim is `Pending` until the Pod exists. The class has reclaim policy `Delete`, so deleting the claim also deletes the volume and its data.
