---
id: env-security-01
title: Run a Pod as a fixed user and group with a group-owned volume
domain: environment
competency: env-security
host: cp1
minutes: 7
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Configure a Security Context for a Pod or Container
    url: https://kubernetes.io/docs/tasks/configure-pod-container/security-context/
  - label: Volumes (emptyDir)
    url: https://kubernetes.io/docs/concepts/storage/volumes/#emptydir
---

## Task

In namespace `env-security-01`, create a Pod named `report-writer` with a single container:

- image `busybox:1.36`, running the command `sleep 3600`
- the process runs as user ID `1500` and primary group ID `2500`
- an `emptyDir` volume is mounted at `/data/out`
- files in that volume are owned by group ID `3500`, and the process also belongs to that group, so it can write there

The Pod must be Running.

## Hints

### Hint

`kubectl run` has no flags for user or group IDs. Generate the Pod with `kubectl run report-writer --image=busybox:1.36 --dry-run=client -o yaml --command -- sleep 3600 > pod.yaml` and edit the file.

### Hint

User and group go in a `securityContext` as `runAsUser` and `runAsGroup`. `kubectl explain pod.spec.securityContext` lists the fields of the Pod level, which apply to all containers.

### Hint

The field that makes a volume group-owned and adds that group to the process is `fsGroup`. It exists only at Pod level (`spec.securityContext`). Add the volume under `spec.volumes` with `emptyDir: {}` and mount it in the container with `volumeMounts`.

## Checks

- Pod report-writer is Running with image busybox:1.36
- The process in the container has UID 1500 and primary GID 2500 (id -u, id -g)
- The Pod's securityContext sets fsGroup 3500
- The volume mounted at /data/out is an emptyDir
- Inside the container /data/out belongs to group 3500

## Solution

```bash
k -n env-security-01 run report-writer --image=busybox:1.36 --dry-run=client -o yaml --command -- sleep 3600 > pod.yaml
vim pod.yaml
```

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: report-writer
  namespace: env-security-01
spec:
  securityContext:
    runAsUser: 1500
    runAsGroup: 2500
    fsGroup: 3500
  containers:
  - name: report-writer
    image: busybox:1.36
    command: ["sleep", "3600"]
    volumeMounts:
    - name: out
      mountPath: /data/out
  volumes:
  - name: out
    emptyDir: {}
```

```bash
k apply -f pod.yaml
k -n env-security-01 exec report-writer -- id                  # uid=1500 gid=2500, and 3500 among the groups
k -n env-security-01 exec report-writer -- ls -ld /data/out    # group 3500
k -n env-security-01 exec report-writer -- touch /data/out/report.txt
```

Why it works: `runAsUser` and `runAsGroup` replace the user and group the image would start with, so the process is no longer root. `fsGroup` takes care of the volume: when it is mounted, the kubelet makes it group-owned by 3500 with the setgid bit, and every container process gets 3500 as an extra group. The process can therefore write there whatever its UID is, and new files inherit the group, which lets containers that run as different users share them. `runAsUser` and `runAsGroup` could also be set on the container; `fsGroup` exists only at Pod level because a volume belongs to the Pod.
