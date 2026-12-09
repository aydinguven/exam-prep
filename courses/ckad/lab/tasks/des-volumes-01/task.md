---
id: des-volumes-01
title: Share a RAM-backed scratch volume
domain: design
competency: des-volumes
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Volumes (emptyDir)
    url: https://kubernetes.io/docs/concepts/storage/volumes/#emptydir
  - label: Ephemeral volumes
    url: https://kubernetes.io/docs/concepts/storage/ephemeral-volumes/
  - label: Configure a Pod to use a volume for storage
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-volume-storage/
---

## Task

In namespace `des-volumes-01`, create a Pod named `cache` in which one container produces a file and a second container may only read it.

1. The Pod has a volume named `scratch` of type `emptyDir` that is kept in memory, not on the node's disk, and is limited to a size of `32Mi` (write it exactly like that).
2. Container `writer`, image `busybox:1.36`, mounts `scratch` at `/out` and runs:

   ```
   sh -c 'while true; do date > /out/now.txt; sleep 5; done'
   ```

3. Container `reader`, image `busybox:1.36`, mounts `scratch` at `/in` **read-only** and runs `sleep 3600`.

When you finish, both containers must be running.

## Hints

### Hint

`kubectl explain pod.spec.volumes.emptyDir` lists the two fields you need: one chooses the storage medium, the other limits the size.

### Hint

The volume is `emptyDir` with `medium: Memory` and `sizeLimit: 32Mi`. Whether a container may write is decided per mount, not per volume: `kubectl explain pod.spec.containers.volumeMounts` shows the field.

### Hint

Generate the Pod with `kubectl run cache --image=busybox:1.36 --dry-run=client -o yaml --command -- sh -c '<writer command>' > cache.yaml`, rename the container to `writer`, add a second container `reader` with `command: ["sleep", "3600"]`, and put `readOnly: true` in the `volumeMounts` entry of `reader` only.

## Checks

- Pod cache is Running with the containers writer and reader both ready
- Volume scratch is a memory-backed emptyDir with sizeLimit 32Mi
- writer mounts scratch at /out and reader mounts it read-only at /in
- Inside container reader, /in is a tmpfs (RAM) filesystem
- reader sees the file written by writer in /in/now.txt and cannot write to /in

## Solution

```bash
k -n des-volumes-01 run cache --image=busybox:1.36 --dry-run=client -o yaml --command -- \
  sh -c 'while true; do date > /out/now.txt; sleep 5; done' > cache.yaml
vim cache.yaml
```

Edit the file until it looks like this:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: cache
  namespace: des-volumes-01
spec:
  volumes:
  - name: scratch
    emptyDir:
      medium: Memory
      sizeLimit: 32Mi
  containers:
  - name: writer
    image: busybox:1.36
    command:
    - sh
    - -c
    - while true; do date > /out/now.txt; sleep 5; done
    volumeMounts:
    - name: scratch
      mountPath: /out
  - name: reader
    image: busybox:1.36
    command: ["sleep", "3600"]
    volumeMounts:
    - name: scratch
      mountPath: /in
      readOnly: true
```

```bash
k apply -f cache.yaml
k -n des-volumes-01 get pod cache                              # READY 2/2
k -n des-volumes-01 exec cache -c reader -- cat /in/now.txt
k -n des-volumes-01 exec cache -c reader -- touch /in/x        # Read-only file system
k -n des-volumes-01 exec cache -c reader -- df -h /in          # tmpfs, 32.0M
```

Why it works: an `emptyDir` normally is a directory on the node's disk. With `medium: Memory` the kubelet mounts a tmpfs instead, a filesystem that lives in RAM: it is fast, it is gone when the Pod is gone, and what is written to it counts against the memory limit of the container that wrote it. `sizeLimit` caps how much the volume may hold. The volume is declared once for the Pod and mounted separately in each container, so each mount has its own path and its own `readOnly` flag: `writer` can write, `reader` gets the same files but any write fails with "Read-only file system".
