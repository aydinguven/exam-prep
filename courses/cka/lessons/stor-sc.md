---
id: stor-sc
title: StorageClasses and dynamic provisioning
domain: storage
competency: stor-sc
order: 3
minutes: 15
---

## The idea

Writing a PersistentVolume by hand for every claim does not scale. With **dynamic provisioning** the cluster creates the volume at the moment somebody claims it.

The recipe for creating volumes is a **StorageClass**. It names a **provisioner**, a program (today almost always a CSI driver) that knows how to create real storage, and the settings to pass to it. The flow is:

1. A user creates a PVC that names a StorageClass.
2. The provisioner of that class sees the claim, creates the storage and a matching PV.
3. The PV is bound to the claim. Nobody wrote a PV.

A StorageClass is cluster-scoped and has no `spec`: its fields sit at the top level.

The lab cluster has one class, `local-path` (provisioner `rancher.io/local-path`). It creates a directory on the node where the Pod runs. It is **not** marked as default.

## A StorageClass, field by field

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: fast
  annotations:
    storageclass.kubernetes.io/is-default-class: "true"   # makes it the default class
provisioner: rancher.io/local-path       # who creates the volumes
reclaimPolicy: Delete                    # copied to each PV; Delete (default) or Retain
volumeBindingMode: WaitForFirstConsumer  # or Immediate (default)
allowVolumeExpansion: true               # claims of this class may be enlarged
```

```bash
kubectl get sc                 # NAME (default), PROVISIONER, RECLAIMPOLICY, VOLUMEBINDINGMODE, ALLOWVOLUMEEXPANSION
kubectl describe sc local-path
```

There is no `kubectl create storageclass`. Copy the example from the docs page "Storage classes", or start from an existing class: `kubectl get sc local-path -o yaml > sc.yaml` and remove the generated metadata.

| Field | Meaning |
|---|---|
| `provisioner` | Required. `kubernetes.io/no-provisioner` means "no dynamic provisioning", used for hand-made local volumes. |
| `reclaimPolicy` | What happens to a dynamically created PV when its claim is deleted. Default `Delete`: the data is gone. |
| `volumeBindingMode: Immediate` | Create and bind the volume as soon as the claim exists. |
| `volumeBindingMode: WaitForFirstConsumer` | Wait until a Pod using the claim is scheduled, then create the volume where that Pod runs. Needed for storage tied to one node or zone. |
| `allowVolumeExpansion` | Permits raising the size of a claim. The driver must support it too. |
| `parameters` | Free-form settings for the provisioner (disk type, file system...). |

## The default class

A claim that does not set `storageClassName` at all gets the default class filled in. The default is whichever class carries the annotation `storageclass.kubernetes.io/is-default-class: "true"`.

```bash
# mark a class as default
kubectl annotate sc fast storageclass.kubernetes.io/is-default-class=true --overwrite
# take the mark away from another class
kubectl annotate sc local-path storageclass.kubernetes.io/is-default-class=false --overwrite
```

`kubectl patch` does the same and is what the docs show:

```bash
kubectl patch sc fast -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}'
```

Keep exactly one default. If two classes are marked, Kubernetes uses the most recently created one. If none is marked, a claim without a class stays `Pending` until a matching classless PV exists (and gets the default class filled in later if one appears).

Three spellings of a claim, three results:

| In the PVC | Result |
|---|---|
| `storageClassName: fast` | Use class `fast` |
| field absent | Use the default class, if there is one |
| `storageClassName: ""` | No class and no dynamic provisioning: bind only to a classless PV |

## Dynamic provisioning in practice

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: cache
  namespace: default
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
  namespace: default
spec:
  containers:
  - name: app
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

After creating only the claim, `kubectl get pvc` shows `Pending` and `kubectl describe pvc cache` says `waiting for first consumer to be created before binding`. That is not an error. As soon as the Pod is scheduled, the provisioner creates a PV named `pvc-<uid>`, the claim turns `Bound` and the Pod starts.

## Reading the symptoms

| Symptom | Cause | Fix |
|---|---|---|
| PVC Pending: `waiting for first consumer` | `WaitForFirstConsumer` and no Pod yet | Create the Pod |
| PVC Pending: `storageclass.storage.k8s.io "x" not found` | Wrong class name in the claim | Recreate the claim with the right name |
| PVC Pending: `no persistent volumes available for this claim and no storage class is set` | No class in the claim and no default class | Name a class, or mark one as default |
| PVC Pending: `waiting for a volume to be created ... by the external provisioner` for minutes | The provisioner Pod is not running | Find and fix the provisioner's Deployment |
| Resize refused | Class lacks `allowVolumeExpansion: true` | Set it on the class with `kubectl edit sc` or `kubectl patch sc` |

## Exam traps

- The API rejects edits to `provisioner`, `parameters`, `reclaimPolicy` and `volumeBindingMode` of an existing class. To change one, save the class to a file, delete it and create it again. Existing PVs are not affected.
- The annotation value is the string `"true"`, in quotes. A bare `true` in YAML is a boolean and the manifest is rejected.
- Making a new class the default does not remove the mark from the old one. Do both steps.
- `reclaimPolicy` in a class and `persistentVolumeReclaimPolicy` in a PV are different field names for the same idea.
- PVs keep the reclaim policy they were created with. To protect existing data, patch the PV itself to `Retain`.

## Find it in the docs

- [Storage classes](https://kubernetes.io/docs/concepts/storage/storage-classes/)
- [Dynamic volume provisioning](https://kubernetes.io/docs/concepts/storage/dynamic-provisioning/)
- [Change the default StorageClass](https://kubernetes.io/docs/tasks/administer-cluster/change-default-storage-class/)

## Try it

```bash
kubectl get sc
kubectl get sc local-path -o yaml
kubectl explain storageclass | less
kubectl get pods -A | grep -i local-path           # the provisioner is an ordinary Pod
kubectl create namespace try-sc
kubectl -n try-sc create -f https://k8s.io/examples/pods/storage/pv-claim.yaml
kubectl -n try-sc get pvc                           # class "manual": Pending, nobody provisions it
kubectl delete namespace try-sc
```

Then do the tasks for this topic.
