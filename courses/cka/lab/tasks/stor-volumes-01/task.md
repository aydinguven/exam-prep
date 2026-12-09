---
id: stor-volumes-01
title: Two containers sharing a scratch volume
domain: storage
competency: stor-volumes
host: cp1
minutes: 8
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Volumes
    url: https://kubernetes.io/docs/concepts/storage/volumes/
  - label: Configure a Pod to use a volume for storage
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-volume-storage/
---

## Task

In namespace `stor-volumes-01` create a Pod named `shared` with two containers that exchange a file through a volume.

- The volume is named `scratch`. It must start empty and be removed together with the Pod; nothing may be stored permanently on a node path of your choosing or in a PersistentVolume.
- Container `writer`: image `busybox:1.36`, command `sh -c "while true; do date >> /data/out.log; sleep 5; done"`, volume mounted at `/data`.
- Container `reader`: image `busybox:1.36`, command `sh -c "tail -F /logs/out.log"`, the same volume mounted at `/logs`, read-only.

## Hints

### Hint

The volume type that lives exactly as long as its Pod is `emptyDir`. It is declared once under `spec.volumes` and can be mounted by any number of containers of the Pod.

### Hint

Generate one container with `kubectl run shared --image=busybox:1.36 --dry-run=client -o yaml -- sh -c "..."`, then rename it and copy it for the second container.

### Hint

Each container gets its own `volumeMounts` entry with `name: scratch`. The mount paths may differ per container. `readOnly: true` on a mount makes it read-only for that container only.

## Checks

- Pod shared is Running with containers writer and reader both ready
- Volume scratch is an emptyDir
- Container reader sees the data written by writer in /logs/out.log
- Container reader cannot write to /logs

## Solution

```bash
k -n stor-volumes-01 run shared --image=busybox:1.36 --dry-run=client -o yaml \
  -- sh -c "while true; do date >> /data/out.log; sleep 5; done" > shared.yaml
vim shared.yaml
```

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: shared
  namespace: stor-volumes-01
spec:
  volumes:
  - name: scratch
    emptyDir: {}
  containers:
  - name: writer
    image: busybox:1.36
    command: ["sh", "-c", "while true; do date >> /data/out.log; sleep 5; done"]
    volumeMounts:
    - name: scratch
      mountPath: /data
  - name: reader
    image: busybox:1.36
    command: ["sh", "-c", "tail -F /logs/out.log"]
    volumeMounts:
    - name: scratch
      mountPath: /logs
      readOnly: true
```

```bash
k apply -f shared.yaml
k -n stor-volumes-01 logs shared -c reader
```

Why it works: an `emptyDir` is an empty directory that the kubelet creates on the node when the Pod is assigned to it, and deletes when the Pod is removed. It survives container restarts but not the Pod. All containers of a Pod can mount the same volume, each at its own path, so `/data/out.log` in `writer` is the same file as `/logs/out.log` in `reader`. `readOnly` is a property of the mount, not of the volume, so only `reader` is restricted.
