---
id: xb-06
title: A new StorageClass and a volume provisioned on demand
domain: storage
competency: stor-sc
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Storage classes
    url: https://kubernetes.io/docs/concepts/storage/storage-classes/
  - label: Persistent volumes
    url: https://kubernetes.io/docs/concepts/storage/persistent-volumes/
  - label: Configure a Pod to use a PersistentVolume for storage
    url: https://kubernetes.io/docs/tutorials/configuration/configure-persistent-volume-storage/
---

## Task

The cluster has a dynamic provisioner called `rancher.io/local-path`.

1. Create a StorageClass `xb-06-fast` that uses this provisioner, with reclaim policy `Retain` and volume binding mode `WaitForFirstConsumer`. It must not be a default class.
2. In namespace `xb-06` create a PersistentVolumeClaim `data`: StorageClass `xb-06-fast`, access mode `ReadWriteOnce`, request `1Gi`.
3. In namespace `xb-06` create a Pod `writer` with image `busybox:1.36` that mounts the claim at `/data` and runs `sh -c 'echo ok > /data/ready && sleep 3600'`. The Pod must be scheduled onto node `w1`.

When you finish, the claim must be `Bound` and the Pod `Running`.

## Hints

### Hint

There is no `kubectl create storageclass`. Copy a StorageClass from the docs or start from `kubectl get sc local-path -o yaml`, then set `provisioner`, `reclaimPolicy` and `volumeBindingMode` and remove everything else. These fields cannot be edited later; delete and recreate the class if one is wrong.

### Hint

With `WaitForFirstConsumer` the claim stays `Pending` until a Pod that uses it is scheduled. That is expected, so create the Pod next. Generate the Pod with `kubectl run writer --image=busybox:1.36 --dry-run=client -o yaml -- sh -c '...'` and add `volumes` and `volumeMounts`.

### Hint

Do not pin the Pod with `nodeName: w1`. That field skips the scheduler, and it is the scheduler that tells the provisioner on which node to create the volume, so the claim would stay `Pending` forever. Use `nodeSelector` with the label `kubernetes.io/hostname: w1` instead.

## Checks

- StorageClass xb-06-fast uses provisioner rancher.io/local-path, reclaim policy Retain and WaitForFirstConsumer
- PVC data is Bound: class xb-06-fast, 1Gi, ReadWriteOnce
- Pod writer is Running on node w1 with image busybox:1.36
- Pod writer mounts the claim data at /data and wrote the file /data/ready

## Solution

```bash
cat <<'EOF' | k apply -f -
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: xb-06-fast
provisioner: rancher.io/local-path
reclaimPolicy: Retain
volumeBindingMode: WaitForFirstConsumer
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data
  namespace: xb-06
spec:
  storageClassName: xb-06-fast
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
---
apiVersion: v1
kind: Pod
metadata:
  name: writer
  namespace: xb-06
spec:
  nodeSelector:
    kubernetes.io/hostname: w1
  containers:
    - name: writer
      image: busybox:1.36
      command: ["sh", "-c", "echo ok > /data/ready && sleep 3600"]
      volumeMounts:
        - name: data
          mountPath: /data
  volumes:
    - name: data
      persistentVolumeClaim:
        claimName: data
EOF

k -n xb-06 get pvc,pod -o wide        # data Bound, writer Running on w1
k get pv                              # a new PV with reclaim policy Retain
```

Why it works: a StorageClass tells Kubernetes which provisioner creates volumes and with which settings. A claim that names the class makes the provisioner create a matching PersistentVolume, so nobody has to create one by hand. `WaitForFirstConsumer` delays that until the scheduler has picked a node for the first Pod using the claim, which matters for node-local storage: the volume is then created on the node where the Pod will run. The `nodeSelector` makes the scheduler pick `w1`. `nodeName` would bypass the scheduler, the claim would never learn its node and both would hang. `Retain` is copied onto the new PV, so the volume and its data stay when the claim is deleted.
