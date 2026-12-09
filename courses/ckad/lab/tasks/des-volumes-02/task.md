---
id: des-volumes-02
title: Claim storage and write to it
domain: design
competency: des-volumes
host: cp1
minutes: 8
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

An application in namespace `des-volumes-02` needs storage that survives the Pod.

1. Create a PersistentVolumeClaim named `reports` that requests `500Mi` (write it exactly like that) with access mode `ReadWriteOnce` from the StorageClass `local-path`.
2. Create a Pod named `reporter`, image `busybox:1.36`, that mounts the claim at `/var/reports` and runs:

   ```
   sh -c 'echo "report store ready" > /var/reports/status.txt; sleep 3600'
   ```

When you finish, the claim must be `Bound` and the Pod must be running.

## Hints

### Hint

There is no `kubectl create` command for a PersistentVolumeClaim. Copy the example from the Persistent Volumes page in the docs and change the name, size, access mode and `storageClassName`. `kubectl get storageclass` shows the classes of this cluster.

### Hint

Right after you create it, the claim is `Pending`. That is not an error here: `kubectl describe pvc reports` says it is waiting for the first consumer. The StorageClass creates the volume only when a Pod that uses the claim is scheduled.

### Hint

In the Pod, declare a volume with `persistentVolumeClaim.claimName: reports` under `spec.volumes` and mount that volume in the container with `mountPath: /var/reports`. Generate the Pod with `kubectl run reporter --image=busybox:1.36 --dry-run=client -o yaml --command -- sh -c '<command>'` and add the two blocks.

## Checks

- PVC reports asks StorageClass local-path for 500Mi with access mode ReadWriteOnce
- PVC reports is Bound
- Pod reporter is Running with image busybox:1.36
- Pod reporter mounts the claim reports at /var/reports
- The file /var/reports/status.txt on the volume contains "report store ready"

## Solution

```bash
k get storageclass          # local-path, not marked (default), VOLUMEBINDINGMODE WaitForFirstConsumer
vim reports.yaml
```

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: reports
  namespace: des-volumes-02
spec:
  storageClassName: local-path
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 500Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: reporter
  namespace: des-volumes-02
spec:
  volumes:
  - name: store
    persistentVolumeClaim:
      claimName: reports
  containers:
  - name: reporter
    image: busybox:1.36
    command:
    - sh
    - -c
    - echo "report store ready" > /var/reports/status.txt; sleep 3600
    volumeMounts:
    - name: store
      mountPath: /var/reports
```

```bash
k apply -f reports.yaml
k -n des-volumes-02 get pvc,pod                 # Pending for a few seconds, then Bound and Running
k -n des-volumes-02 exec reporter -- cat /var/reports/status.txt
```

Why it works: a PersistentVolumeClaim is a request for storage: how much, which access mode, which StorageClass. The class `local-path` has a provisioner that creates a matching PersistentVolume on demand and binds it to the claim. In this cluster no class is the default, so a claim that leaves out `storageClassName` would wait forever. The class also uses the binding mode `WaitForFirstConsumer`: the volume is created only when a Pod using the claim has been scheduled, on the node that Pod landed on, so a claim without a Pod stays `Pending`. The Pod refers to the claim by name in `spec.volumes` and mounts it like any other volume. The file is now on the PersistentVolume: delete the Pod and start a new one with the same claim, and `status.txt` is still there.
