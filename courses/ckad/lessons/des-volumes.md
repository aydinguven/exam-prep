---
id: des-volumes
title: Persistent and ephemeral volumes
domain: design
competency: des-volumes
order: 4
minutes: 20
---

## The idea

Files a container writes to its own filesystem are lost when that container restarts, and other containers cannot see them. A **volume** fixes both. It is a directory that is declared once in the Pod (`spec.volumes`) and mounted into one or more containers (`volumeMounts`).

There are two families:

- **Ephemeral** volumes belong to the Pod and are removed with it: `emptyDir`, `configMap`, `secret`, `projected`.
- **Persistent** storage outlives the Pod. The Pod asks for it through a PersistentVolumeClaim.

## Ephemeral volumes

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: scratch-demo
spec:
  volumes:
  - name: work
    emptyDir: {}                 # empty directory on the node's disk
  - name: fast
    emptyDir:
      medium: Memory             # kept in RAM (tmpfs); counts against the memory limit
      sizeLimit: 64Mi            # size cap
  - name: conf
    configMap:
      name: kube-root-ca.crt     # this ConfigMap exists in every namespace
  containers:
  - name: app
    image: busybox:1.36
    command: ["sh", "-c", "date > /work/started; sleep 3600"]
    volumeMounts:
    - name: work
      mountPath: /work
    - name: fast
      mountPath: /cache
    - name: conf
      mountPath: /etc/ca
      readOnly: true             # this container cannot write here
    - name: conf
      mountPath: /etc/ssl/root.crt
      subPath: ca.crt            # one file of the volume, not the whole directory
```

An `emptyDir` starts empty when the Pod is placed on a node and is deleted with the Pod. It is the standard way to share files between the containers of one Pod.

The other types, each in one line (they have their own lessons):

- `configMap`: every key of a ConfigMap becomes a file.
- `secret`: the same for a Secret, kept in memory on the node.
- `projected`: several sources (ConfigMaps, Secrets, Pod fields, a ServiceAccount token) combined in one directory.
- `hostPath`: a directory of the node itself. Avoid it: the files are on that one node only, the Pod may run on another one next time, and it gives the container access to the host.

`readOnly` and `subPath` are set per mount, so one container can write to a volume while another only reads it.

## Persistent storage: claim it, then mount it

Three objects are involved. As a developer you write only the first:

- **PersistentVolumeClaim (PVC)**: your request, in your namespace: how much, which access mode, which class.
- **PersistentVolume (PV)**: the actual storage, a cluster-wide object.
- **StorageClass**: a recipe that creates a PV for a claim on demand (**dynamic provisioning**).

`kubectl` has no create command for a PVC. Copy the example from the docs and change it:

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: data
spec:
  storageClassName: local-path   # leave it out and the cluster's default class is used
  accessModes:
  - ReadWriteOnce
  resources:
    requests:
      storage: 1Gi
---
apiVersion: v1
kind: Pod
metadata:
  name: app
spec:
  volumes:
  - name: store
    persistentVolumeClaim:
      claimName: data            # a PVC in the same namespace
  containers:
  - name: app
    image: busybox:1.36
    command: ["sh", "-c", "date >> /data/starts.log; sleep 3600"]
    volumeMounts:
    - name: store
      mountPath: /data
```

| Access mode | Short | The volume can be mounted |
|---|---|---|
| `ReadWriteOnce` | RWO | read-write by Pods on one node |
| `ReadOnlyMany` | ROX | read-only on many nodes |
| `ReadWriteMany` | RWX | read-write on many nodes |
| `ReadWriteOncePod` | RWOP | read-write by exactly one Pod |

```bash
kubectl get storageclass          # which classes exist, which is "(default)", VOLUMEBINDINGMODE
kubectl get pvc                   # STATUS, bound VOLUME, capacity, access modes, class
kubectl describe pvc data         # the events say why a claim is Pending
```

### This lab: local-path

The lab has one StorageClass, `local-path`. Two things about it confuse people:

- It is **not the default class**. A PVC without `storageClassName` finds no class and stays `Pending` forever. Always name it here.
- Its binding mode is **WaitForFirstConsumer**. The volume is created only when a Pod that uses the claim has been scheduled, on that Pod's node. A new PVC therefore shows `Pending` with the event `waiting for first consumer to be created before binding`. That is not an error: create the Pod and the claim becomes `Bound`.

## What happens to the data

| Storage | Container restarts | Pod is deleted |
|---|---|---|
| Container filesystem | Lost | Lost |
| `emptyDir` | Kept | Lost |
| PVC | Kept | Kept: a new Pod with the same `claimName` sees the files. |

The data of a PVC goes when the PVC itself is deleted and the reclaim policy of its volume is `Delete`, the usual setting for dynamically provisioned volumes.

## Exam traps

| Symptom | Cause | Fix |
|---|---|---|
| PVC `Pending`, event "waiting for first consumer" | Normal with `WaitForFirstConsumer` | Create the Pod that uses it |
| PVC `Pending`, event about no storage class or a class "not found" | `storageClassName` missing (no default class) or misspelled | Delete the PVC and create it again with the right class |
| Pod `Pending`, event `persistentvolumeclaim "x" not found` | `claimName` does not match a PVC in the Pod's namespace | Recreate the Pod with the right name |

- Almost nothing in a PVC can be edited after creation (only a larger size, if the class allows it). To change the class or access mode, delete and recreate it. A PVC that a Pod still uses stays `Terminating` until that Pod is gone.
- A Pod's volumes cannot be edited either: `kubectl get pod app -o yaml > app.yaml`, fix the file, `kubectl replace --force -f app.yaml`.
- Write sizes exactly as the task gives them. `1G` (1000 x 1000 x 1000 bytes) is less than `1Gi` (1024 x 1024 x 1024 bytes).

## Find it in the docs

- [Volumes](https://kubernetes.io/docs/concepts/storage/volumes/) (emptyDir, hostPath, subPath)
- [Persistent Volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/) (PVC example, access modes, claims as volumes)
- [Storage Classes](https://kubernetes.io/docs/concepts/storage/storage-classes/) (default class, volume binding mode)
- [Ephemeral volumes](https://kubernetes.io/docs/concepts/storage/ephemeral-volumes/)
- [Configure a Pod to use a volume for storage](https://kubernetes.io/docs/tasks/configure-pod-container/configure-volume-storage/)

## Try it

Save the PVC and Pod from "Persistent storage" as `data.yaml`, then:

```bash
kubectl create namespace try-volumes
kubectl get storageclass
kubectl -n try-volumes apply -f data.yaml
kubectl -n try-volumes describe pvc data | tail -n 3      # the events
kubectl -n try-volumes wait --for=condition=Ready pod/app --timeout=120s
kubectl -n try-volumes get pvc data                       # Bound
kubectl -n try-volumes delete pod app --grace-period=1
kubectl -n try-volumes apply -f data.yaml                 # new Pod, same claim
kubectl -n try-volumes wait --for=condition=Ready pod/app --timeout=120s
kubectl -n try-volumes exec app -- cat /data/starts.log   # two lines
kubectl delete namespace try-volumes
```

Then do the tasks for this topic.
