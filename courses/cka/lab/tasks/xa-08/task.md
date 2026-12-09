---
id: xa-08
title: Provide existing node storage to a Pod
domain: storage
competency: stor-pvc
host: cp1
minutes: 9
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

Node `w1` has a directory `/opt/cka/xa-08` with web content in it. Make it available to a Pod through a statically provisioned volume.

1. Create a PersistentVolume named `xa-08-pv`: capacity `1Gi`, access mode `ReadWriteOnce`, reclaim policy `Retain`, storage class name `xa-08-manual`, backed by the host path `/opt/cka/xa-08`.
2. Create a PersistentVolumeClaim named `data` in namespace `xa-08` that requests `500Mi` with access mode `ReadWriteOnce` and binds to `xa-08-pv`.
3. Create a Pod named `store` in namespace `xa-08` with image `nginx:1.27` that mounts the claim at `/usr/share/nginx/html`. The Pod must run on node `w1`, because that is where the directory is.

No StorageClass object named `xa-08-manual` exists, and you do not need to create one.

## Hints

### Hint

The docs page "Configure a Pod to use a PersistentVolume for storage" has all three manifests (PV with `hostPath`, PVC, Pod). Copy them and change names, sizes and paths.

### Hint

A claim binds to a volume when the storage class name is the same on both, the access mode is offered by the volume and the volume is at least as large as the request. If the PVC stays `Pending`, compare `storageClassName` on both objects. `kubectl describe pvc data` shows the reason.

### Hint

A `hostPath` volume uses the directory of whatever node the Pod lands on. Pin the Pod with `spec.nodeName: w1` or with a `nodeSelector` on `kubernetes.io/hostname: w1`. Verify with `kubectl -n xa-08 exec store -- cat /usr/share/nginx/html/index.html`.

## Checks

- PersistentVolume xa-08-pv has 1Gi, ReadWriteOnce and storage class xa-08-manual
- PersistentVolume xa-08-pv uses hostPath /opt/cka/xa-08 with reclaim policy Retain
- PersistentVolumeClaim data requests 500Mi and is Bound to xa-08-pv
- Pod store runs nginx:1.27 on w1 and uses claim data
- The content of the node directory is visible at /usr/share/nginx/html in the Pod

## Solution

```bash
cat <<'EOF' | k apply -f -
apiVersion: v1
kind: PersistentVolume
metadata:
  name: xa-08-pv
spec:
  capacity:
    storage: 1Gi
  accessModes:
    - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain
  storageClassName: xa-08-manual
  hostPath:
    path: /opt/cka/xa-08
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data
  namespace: xa-08
spec:
  accessModes:
    - ReadWriteOnce
  storageClassName: xa-08-manual
  resources:
    requests:
      storage: 500Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: store
  namespace: xa-08
spec:
  nodeName: w1
  containers:
    - name: nginx
      image: nginx:1.27
      volumeMounts:
        - name: data
          mountPath: /usr/share/nginx/html
  volumes:
    - name: data
      persistentVolumeClaim:
        claimName: data
EOF

k get pv xa-08-pv
k -n xa-08 get pvc data                       # Bound to xa-08-pv
k -n xa-08 get pod store -o wide
k -n xa-08 exec store -- cat /usr/share/nginx/html/index.html
```

Why it works: a PersistentVolume describes a piece of real storage, a PersistentVolumeClaim is a request for storage, and the control plane binds a claim to a free volume that satisfies it. Here the match is made on the storage class name `xa-08-manual` (just a label when no StorageClass object exists), the access mode and the size: a 500Mi request fits into a 1Gi volume, and the claim then owns the whole volume. The Pod refers only to the claim. Because `hostPath` means "this directory on the node where the Pod runs", the Pod is pinned to `w1`. `Retain` keeps the volume and its data when the claim is deleted.
