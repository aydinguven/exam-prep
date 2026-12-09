---
id: stor-pvc
title: PersistentVolumes and PersistentVolumeClaims
domain: storage
competency: stor-pvc
order: 2
minutes: 25
---

## The idea

Persistent storage is split into two objects so that two different people can do their part.

- The **PersistentVolume** (PV) is the supply: one real piece of storage, described by an administrator (or created automatically). It is cluster-scoped.
- The **PersistentVolumeClaim** (PVC) is the demand: "I need 1Gi that I can mount read-write". It lives in a namespace, next to the Pods that use it.

The control plane **binds** each claim to one suitable volume. The binding is exclusive, one to one: a 10Gi volume bound to a 1Gi claim is fully taken. A Pod never names a PV, only the claim.

Creating PVs by hand first is called **static provisioning**. Letting a StorageClass create them on demand is **dynamic provisioning**, the subject of the next lesson.

## Binding rules

A claim binds to a volume only if all of these hold:

| Property | Rule |
|---|---|
| Capacity | PV capacity is greater than or equal to the request |
| Access modes | The PV offers every mode the claim asks for |
| `storageClassName` | Identical on both. A name works as a plain label even when no StorageClass object exists. `""` on the claim means "only PVs without a class". |
| `volumeMode` | Identical (`Filesystem` by default) |
| `selector` (optional) | The PV's labels match the claim's `selector.matchLabels` |
| `volumeName` (optional) | The claim names one PV; only that one is considered |
| State | The PV is `Available` |

If several volumes fit, the smallest one that satisfies the claim is chosen.

## Static provisioning, end to end

There is no imperative command for PVs or PVCs. Copy the examples from the docs page "Configure a Pod to use a PersistentVolume for storage" and adjust.

```yaml
apiVersion: v1
kind: PersistentVolume
metadata:
  name: pv-data
  labels:
    tier: gold
spec:
  capacity:
    storage: 1Gi
  accessModes:
  - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain
  storageClassName: manual
  hostPath:
    path: /srv/data
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data
  namespace: default
spec:
  storageClassName: manual         # must equal the PV's
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 500Mi               # at most the PV's capacity
  selector:                        # optional extra filter on PV labels
    matchLabels:
      tier: gold
---
apiVersion: v1
kind: Pod
metadata:
  name: app
  namespace: default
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
      claimName: data              # a claim in the Pod's own namespace
```

```bash
kubectl get pv,pvc                 # STATUS Bound on both, CLAIM shows default/data
kubectl describe pvc data          # events explain a Pending claim; "Used By" lists Pods
```

After binding, the claim reports the full capacity of the volume (1Gi here), not the 500Mi it asked for.

## Why a claim stays Pending

| Event in `kubectl describe pvc` | Cause | Fix |
|---|---|---|
| `no persistent volumes available for this claim and no storage class is set` | No Available PV matches | Compare capacity, access modes and class of PV and PVC; create a fitting PV or correct the claim |
| `storageclass.storage.k8s.io "x" not found` | The claim names a class for which neither a StorageClass nor a matching PV exists (often a typo) | Correct `storageClassName` |
| `waiting for first consumer to be created before binding` | The class uses `WaitForFirstConsumer` | Nothing is wrong: create the Pod that uses the claim |
| One of the events above, and `kubectl get pv` shows the fitting PV as `Released` | That PV still belongs to a deleted claim | Clear its `claimRef` (see below) |

A claim's `spec` is immutable except for the requested size. To change access modes or the class: save it to a file, delete the claim, edit, create it again. A Pod that references a missing or unbound claim stays `Pending` with an event such as `unbound immediate PersistentVolumeClaims`.

## Expanding a claim

```bash
kubectl patch pvc data -p '{"spec":{"resources":{"requests":{"storage":"2Gi"}}}}'
kubectl describe pvc data          # conditions and events show the progress
```

This only works when the claim's StorageClass has `allowVolumeExpansion: true` and the storage driver supports resizing. Otherwise the API server answers `only dynamically provisioned pvc can be resized and the storageclass that provisions the pvc must support resize`. A claim can grow but never shrink. No new PV is created; the existing one is enlarged, and the file system grows once a Pod uses the claim.

## Deleting, and what Retain means

Deleting a claim that a Pod still uses does not happen at once: the claim shows `Terminating` until the Pod is gone (a protection finalizer). Delete the Pod first.

With reclaim policy `Delete`, the PV and its data go with the claim. With `Retain`, the PV stays, its data is untouched, and its STATUS becomes `Released`. A Released PV is not handed to a new claim, because `spec.claimRef` still points at the old one. To use the same PV again, remove that reference:

```bash
kubectl patch pv pv-data -p '{"spec":{"claimRef":null}}'
kubectl get pv pv-data             # Available again; a matching claim can bind
```

You can also **reserve** a PV for one claim in advance: set `volumeName: pv-data` in the claim, or write a `claimRef` with `name` and `namespace` into the PV.

## Exam traps

- A mismatch in `storageClassName` is the most common reason for Pending. A PV with class `manual` never binds to a claim without a class, and the other way round.
- If the cluster has a default StorageClass, a claim without `storageClassName` gets that class filled in, and will not bind to your classless PV. Write `storageClassName: ""` to say "no class".
- Requesting more than the PV offers (1Gi PV, 2Gi request) never binds. Less is fine.
- `kubectl delete pv` on a bound PV hangs in `Terminating`. Delete the Pod, then the claim, then the PV.
- PVC and Pod must be in the same namespace. The PV has none.

## Find it in the docs

- [Persistent volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/)
- [Configure a Pod to use a PersistentVolume for storage](https://kubernetes.io/docs/tutorials/configuration/configure-persistent-volume-storage/)
- [Change the reclaim policy of a PersistentVolume](https://kubernetes.io/docs/tasks/administer-cluster/change-pv-reclaim-policy/)

## Try it

```bash
kubectl get pv,pvc -A                              # what exists right now
kubectl get sc                                     # is any class marked (default)?
kubectl explain pvc.spec | less                    # the fields of a claim
kubectl create namespace try-pvc
kubectl -n try-pvc create -f https://k8s.io/examples/pods/storage/pv-claim.yaml
kubectl -n try-pvc describe pvc task-pv-claim | tail -4    # Pending: read the reason
kubectl delete namespace try-pvc
```

Then do the tasks for this topic.
