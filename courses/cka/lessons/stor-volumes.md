---
id: stor-volumes
title: Volume types, access modes and reclaim policies
domain: storage
competency: stor-volumes
order: 1
minutes: 22
---

## The idea

Files written inside a container are lost when the container restarts, and two containers cannot see each other's files. A **volume** solves both: it is a directory that is declared once in the Pod (`spec.volumes`) and mounted into one or more containers (`volumeMounts`).

Volumes come in two families:

- **Ephemeral** volumes belong to the Pod and disappear with it: `emptyDir`, `configMap`, `secret`, `projected`.
- **Persistent** storage outlives the Pod. It is described by a cluster object, the **PersistentVolume** (PV), and requested by a Pod through a **PersistentVolumeClaim** (PVC). The next lesson covers claims; this one covers the properties a PV has.

The pattern is always the same two steps: name a volume under `spec.volumes`, then mount that name under the container.

## Volume types inside a Pod

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: volumes-demo
spec:
  volumes:
  - name: scratch
    emptyDir: {}                   # empty directory, lives as long as the Pod
  - name: mem
    emptyDir:
      medium: Memory               # RAM-backed (tmpfs), counts against the memory limit
      sizeLimit: 64Mi
  - name: host
    hostPath:
      path: /var/log               # a directory of the node the Pod runs on
      type: Directory              # must already exist; DirectoryOrCreate creates it
  - name: conf
    configMap:
      name: kube-root-ca.crt       # this ConfigMap exists in every namespace
  - name: bundle
    projected:                     # several sources combined in one directory
      sources:
      - configMap:
          name: kube-root-ca.crt
      - downwardAPI:
          items:
          - path: labels
            fieldRef:
              fieldPath: metadata.labels
  containers:
  - name: writer
    image: busybox:1.36
    command: ["sh", "-c", "while true; do date >> /data/out.log; sleep 5; done"]
    volumeMounts:
    - name: scratch
      mountPath: /data
  - name: reader
    image: busybox:1.36
    command: ["sh", "-c", "tail -F /in/out.log"]
    volumeMounts:
    - name: scratch
      mountPath: /in
      readOnly: true               # read-only for this container only
    - name: host
      mountPath: /host-logs
      readOnly: true
    - name: conf
      mountPath: /etc/ca
    - name: bundle
      mountPath: /etc/bundle
    - name: mem
      mountPath: /cache
```

| Type | Lifetime | Typical use |
|---|---|---|
| `emptyDir` | The Pod. Survives container restarts, not Pod deletion. | Share files between containers, scratch space |
| `hostPath` | The node. Data stays on that one node. | Node agents reading host files. A security risk; a Pod moved to another node sees other data. |
| `configMap` / `secret` | The Pod; content follows the object | Config files, credentials (a Secret volume uses `secretName`) |
| `projected` | The Pod | Combine ConfigMaps, Secrets, downward API and service account tokens under one path |
| `persistentVolumeClaim` | Independent of the Pod | Real data |

## PersistentVolume properties

```yaml
apiVersion: v1
kind: PersistentVolume
metadata:
  name: pv-demo                    # cluster-scoped: no namespace
spec:
  capacity:
    storage: 2Gi
  accessModes:
  - ReadWriteOnce
  volumeMode: Filesystem           # default; the other value is Block
  persistentVolumeReclaimPolicy: Retain
  storageClassName: manual
  hostPath:
    path: /srv/demo
```

**Access modes** say how the volume may be mounted. They describe what the storage can do; Kubernetes does not enforce write protection with them.

| Mode | Short | Meaning |
|---|---|---|
| `ReadWriteOnce` | RWO | Read-write by one **node**. Several Pods on that node can share it. |
| `ReadOnlyMany` | ROX | Read-only by many nodes |
| `ReadWriteMany` | RWX | Read-write by many nodes (needs storage such as NFS) |
| `ReadWriteOncePod` | RWOP | Read-write by exactly one **Pod** in the cluster (CSI volumes only) |

`kubectl get pv` prints the short forms. A hostPath volume only supports RWO.

**volumeMode**: `Filesystem` gives the container a mounted directory (`volumeMounts`). `Block` hands it a raw device (`volumeDevices`), which is rare.

**Reclaim policy** decides what happens to the PV when its claim is deleted:

| Policy | After the claim is deleted | Default for |
|---|---|---|
| `Retain` | PV and data are kept. The PV shows `Released` and cannot be claimed again until an administrator cleans up. | PVs you create by hand |
| `Delete` | PV and the underlying storage are removed. | PVs created dynamically by a StorageClass |
| `Recycle` | Deprecated. Do not use. | - |

Change the policy of an existing PV:

```bash
kubectl patch pv pv-demo -p '{"spec":{"persistentVolumeReclaimPolicy":"Retain"}}'
```

A PV moves through four phases, shown in the STATUS column: `Available` (free), `Bound` (in use by a claim), `Released` (claim deleted, not yet reclaimed), `Failed` (automatic reclaim went wrong).

A hostPath PV says nothing about which node holds the directory. The volume type made for a directory or disk on one particular node is `local`, and it must name that node:

```yaml
apiVersion: v1
kind: PersistentVolume
metadata:
  name: pv-local
spec:
  capacity:
    storage: 2Gi
  accessModes:
  - ReadWriteOnce
  persistentVolumeReclaimPolicy: Retain
  storageClassName: manual
  local:
    path: /srv/local               # must already exist on the node
  nodeAffinity:                    # required for a local volume
    required:
      nodeSelectorTerms:
      - matchExpressions:
        - key: kubernetes.io/hostname
          operator: In
          values: ["w1"]
```

The scheduler reads that `nodeAffinity` and places every Pod that uses the volume on `w1`. Local volumes are always created by hand; there is no dynamic provisioning for them.

## When it goes wrong

| Symptom | Cause | Fix |
|---|---|---|
| Pod stuck in `ContainerCreating`, event `MountVolume.SetUp failed ... hostPath type check failed` | `type: Directory` but the path does not exist on that node | Create the directory on the node, or use `DirectoryOrCreate` |
| `ContainerCreating`, event `configmap "x" not found` | Volume refers to a missing ConfigMap or Secret | Create it; the kubelet retries |
| Pod rejected: `volumeMounts[0].name: Not found` | Mount name does not match any entry in `spec.volumes` | Make the two names equal |
| Data gone after the Pod was recreated | It was in an `emptyDir`, or in a `hostPath` and the Pod moved to another node | Use a PersistentVolumeClaim |

## Exam traps

- `volumes` is a field of the Pod `spec`; `volumeMounts` is a field of each container. The `name` links them and must match exactly.
- A hostPath directory lives on the node where the Pod runs, not on `cp1` where you type. Check with `ssh`.
- RWO is per node, not per Pod. Only RWOP guarantees a single Pod.
- A mount hides what the image had at that path. Mounting an empty volume at `/usr/share/nginx/html` gives nginx an empty web root (HTTP 403).
- PVs have no namespace. Do not add `-n` and do not expect to find them with `kubectl get all`.

## Find it in the docs

- [Volumes](https://kubernetes.io/docs/concepts/storage/volumes/)
- [Volume types: local](https://kubernetes.io/docs/reference/storage/volume-types/#local)
- [Persistent volumes](https://kubernetes.io/docs/concepts/storage/persistent-volumes/)
- [Projected volumes](https://kubernetes.io/docs/concepts/storage/projected-volumes/)
- [Change the reclaim policy of a PersistentVolume](https://kubernetes.io/docs/tasks/administer-cluster/change-pv-reclaim-policy/)

## Try it

```bash
kubectl create namespace try-vol
kubectl -n try-vol run box --image=busybox:1.36 --dry-run=client -o yaml -- sleep 3600 > /tmp/box.yaml
# edit /tmp/box.yaml: add an emptyDir volume "scratch" mounted at /data, then:
kubectl apply -f /tmp/box.yaml
kubectl -n try-vol exec box -- sh -c 'echo hi > /data/x; ls -l /data'
kubectl -n try-vol exec box -- ls /var/run/secrets/kubernetes.io/serviceaccount   # a projected volume every Pod gets
kubectl -n try-vol get pod box -o jsonpath='{.spec.volumes[*].name}'; echo
kubectl get pv                                    # ACCESS MODES, RECLAIM POLICY, STATUS
kubectl delete namespace try-vol
```

Then do the tasks for this topic.
