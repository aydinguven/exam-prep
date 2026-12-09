---
id: xb-14
title: A claim that stays Pending
domain: storage
competency: stor-pvc
host: cp1
minutes: 7
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Persistent volumes
    url: https://kubernetes.io/docs/concepts/storage/persistent-volumes/
  - label: Configure a Pod to use a PersistentVolume for storage
    url: https://kubernetes.io/docs/tutorials/configuration/configure-persistent-volume-storage/
---

## Task

In namespace `xb-14`, Pod `app` is stuck in `Pending` because its PersistentVolumeClaim `data` never binds. An administrator prepared the PersistentVolume `xb-14-pv` for exactly this claim.

Fix the problem so that the claim `data` is `Bound` to `xb-14-pv` and Pod `app` is `Running` with the volume mounted at `/data`.

- The PersistentVolume `xb-14-pv` is correct and must not be changed.
- The claim must keep the name `data` and must not use a StorageClass.
- The manifest the Pod was created from is at `/opt/cka/xb-14/app.yaml`, in case you need to recreate it.

## Hints

### Hint

`kubectl -n xb-14 describe pvc data` says no persistent volume is available for the claim. A claim binds only to a volume that satisfies everything it asks for. Put `kubectl get pv xb-14-pv` and `kubectl -n xb-14 get pvc data` side by side and compare capacity, access modes and StorageClass.

### Hint

A volume can only serve a claim that requests at most its capacity and an access mode the volume offers. More than one of these may be wrong here.

### Hint

The requested size can only grow and access modes cannot be edited on an existing claim, so the claim has to be deleted and created again. A claim that is in use by a Pod is not removed until that Pod is gone: delete the Pod first, then the claim, then create the corrected claim and the Pod again.

## Checks

- PVC data is Bound to PersistentVolume xb-14-pv
- PersistentVolume xb-14-pv is Bound and still 1Gi, ReadWriteOnce, without a StorageClass
- Pod app is Running with the claim data mounted at /data

## Solution

```bash
k -n xb-14 describe pvc data | tail -3     # no persistent volumes available for this claim
k get pv xb-14-pv                          # 1Gi   RWO   Available
k -n xb-14 get pvc data -o yaml            # asks for 2Gi and ReadWriteMany

k -n xb-14 get pvc data -o yaml > /opt/cka/xb-14/pvc.yaml
k -n xb-14 delete pod app
k -n xb-14 delete pvc data

cat <<'EOF' | k apply -f -
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data
  namespace: xb-14
spec:
  storageClassName: ""
  accessModes:
    - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
EOF

k apply -f /opt/cka/xb-14/app.yaml
k -n xb-14 get pvc,pod -o wide             # data Bound to xb-14-pv, app Running on w1
```

Why it works: for a claim without a StorageClass, Kubernetes looks for an existing PersistentVolume that also has no class, offers the requested access mode and is at least as large as the request. The claim asked for 2Gi and `ReadWriteMany`, the volume offers 1Gi and `ReadWriteOnce`, so nothing matched and the claim waited forever, and the Pod with it. These fields cannot be corrected on an existing claim, so it is recreated with values the volume can satisfy. `storageClassName: ""` (an explicit empty string) is important: it means "no class, do not provision dynamically", so a default StorageClass cannot step in and create a different volume. The Pod then follows the volume's node affinity onto `w1`.
