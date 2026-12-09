---
id: mb-17
title: Hand over files through a RAM volume
domain: design
competency: des-volumes
host: cp1
minutes: 6
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Volumes (emptyDir)
    url: https://kubernetes.io/docs/concepts/storage/volumes/#emptydir
  - label: Configure a Pod to use a volume for storage
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-volume-storage/
---

## Task

In namespace `mb-17`, create a Pod named `scan-buffer` in which one container collects scan batches and a second container may only read them.

1. The Pod has a volume named `spool` of type `emptyDir` that is kept in memory, not on the node's disk, and is limited to a size of `24Mi` (write it exactly like that).
2. Container `collector`, image `busybox:1.36`, mounts `spool` at `/spool` and runs:

   ```
   sh -c 'echo "batch 7731 ready" > /spool/batch.txt && sleep 3600'
   ```

3. Container `shipper`, image `busybox:1.36`, mounts `spool` **read-only** at `/incoming` and runs `sleep 3600`.

When you finish, both containers must be running.

## Hints

### Hint

`kubectl run scan-buffer --image=busybox:1.36 --dry-run=client -o yaml --command -- sh -c '<collector command>' > buffer.yaml` writes the Pod with its first container. Rename that container to `collector` and add the second one by hand.

### Hint

`kubectl explain pod.spec.volumes.emptyDir` lists the two fields of the volume: one picks the storage medium, the other limits the size. Whether a container may write is decided per mount: `kubectl explain pod.spec.containers.volumeMounts`.

### Hint

The volume is `emptyDir` with `medium: Memory` and `sizeLimit: 24Mi`. Put `readOnly: true` only in the `volumeMounts` entry of `shipper`. Test with `kubectl -n mb-17 exec scan-buffer -c shipper -- cat /incoming/batch.txt`.

## Checks

- Pod scan-buffer is Running with the containers collector and shipper both ready
- Volume spool is a memory-backed emptyDir with sizeLimit 24Mi
- collector mounts spool at /spool and shipper mounts it read-only at /incoming
- shipper reads batch 7731 ready from /incoming/batch.txt, on a tmpfs, and cannot write to /incoming

## Solution

```bash
k -n mb-17 run scan-buffer --image=busybox:1.36 --dry-run=client -o yaml --command -- \
  sh -c 'echo "batch 7731 ready" > /spool/batch.txt && sleep 3600' > buffer.yaml
vim buffer.yaml
```

Edit the file until it looks like this:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: scan-buffer
  namespace: mb-17
spec:
  volumes:
  - name: spool
    emptyDir:
      medium: Memory
      sizeLimit: 24Mi
  containers:
  - name: collector
    image: busybox:1.36
    command:
    - sh
    - -c
    - echo "batch 7731 ready" > /spool/batch.txt && sleep 3600
    volumeMounts:
    - name: spool
      mountPath: /spool
  - name: shipper
    image: busybox:1.36
    command: ["sleep", "3600"]
    volumeMounts:
    - name: spool
      mountPath: /incoming
      readOnly: true
```

```bash
k apply -f buffer.yaml
k -n mb-17 get pod scan-buffer                                       # READY 2/2
k -n mb-17 exec scan-buffer -c shipper -- cat /incoming/batch.txt    # batch 7731 ready
k -n mb-17 exec scan-buffer -c shipper -- touch /incoming/x          # Read-only file system
k -n mb-17 exec scan-buffer -c shipper -- df -h /incoming            # tmpfs, 24.0M
```

Why it works: an `emptyDir` lives as long as the Pod and is shared by every container that mounts it. With `medium: Memory` the kubelet mounts a tmpfs, a filesystem in RAM, and `sizeLimit` caps how much it may hold; what is written there counts as memory used by the container that wrote it. Each container mounts the volume at its own path, so the file that `collector` writes as `/spool/batch.txt` appears in `shipper` as `/incoming/batch.txt`. `readOnly: true` belongs to the mount, not to the volume: `shipper` reads the same files, but every write fails with "Read-only file system".
