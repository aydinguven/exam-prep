---
id: stor-pvc-01
title: Claim an existing volume and mount it
domain: storage
competency: stor-pvc
host: cp1
minutes: 8
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Configure a Pod to use a PersistentVolume for storage
    url: https://kubernetes.io/docs/tutorials/configuration/configure-persistent-volume-storage/
  - label: Persistent volumes
    url: https://kubernetes.io/docs/concepts/storage/persistent-volumes/
---

## Task

An administrator has created the PersistentVolume `stor-pvc-01-pv`. Look at it before you start.

1. In namespace `stor-pvc-01` create a PersistentVolumeClaim named `data` that requests `500Mi` with access mode `ReadWriteOnce` and binds to `stor-pvc-01-pv`.
2. In the same namespace create a Pod named `app` with image `nginx:1.27` that mounts the claim at `/usr/share/nginx/html`.

## Hints

### Hint

`kubectl get pv stor-pvc-01-pv` shows the capacity, the access modes and the STORAGECLASS column. A claim binds to a volume only if all three fit.

### Hint

The claim must name the same `storageClassName` as the volume (`stor-pvc-01-manual`), ask for an access mode the volume offers, and request no more than its capacity. Copy the PersistentVolumeClaim example from the docs task page.

### Hint

In the Pod, the claim is a volume of type `persistentVolumeClaim` with `claimName: data`. Mount it in the container with `volumeMounts`, exactly like any other volume.

## Checks

- PVC data is Bound to PV stor-pvc-01-pv
- PVC data requests 500Mi with access mode ReadWriteOnce
- Pod app is Running
- Pod app mounts the claim data at /usr/share/nginx/html

## Solution

```bash
k get pv stor-pvc-01-pv        # 1Gi, RWO, class stor-pvc-01-manual
vim pvc.yaml
```

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data
  namespace: stor-pvc-01
spec:
  storageClassName: stor-pvc-01-manual
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 500Mi
---
apiVersion: v1
kind: Pod
metadata:
  name: app
  namespace: stor-pvc-01
spec:
  containers:
  - name: app
    image: nginx:1.27
    volumeMounts:
    - name: web
      mountPath: /usr/share/nginx/html
  volumes:
  - name: web
    persistentVolumeClaim:
      claimName: data
```

```bash
k apply -f pvc.yaml
k -n stor-pvc-01 get pvc,pod
```

Why it works: the control plane looks for a PersistentVolume that satisfies the claim: same `storageClassName`, access modes that include the requested one, capacity at least as large as the request. `stor-pvc-01-pv` fits, so the two are bound one to one. The claim then shows the capacity of the whole volume (1Gi), not the 500Mi it asked for, because a volume is never split. The Pod never mentions the PV; it only references the claim in its own namespace.
