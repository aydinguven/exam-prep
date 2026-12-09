---
id: ma-06
title: A locked-down Pod with one writable directory
domain: environment
competency: env-security
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Configure a security context for a Pod or container
    url: https://kubernetes.io/docs/tasks/configure-pod-container/security-context/
  - label: Volumes, emptyDir
    url: https://kubernetes.io/docs/concepts/storage/volumes/#emptydir
---

## Task

Create a Pod named `ledger` in namespace `ma-06` with one container named `ledger`, image `busybox:1.36`, command `sleep 86400`, and these security settings:

- the process runs with user ID `2000` and group ID `3000`
- privilege escalation is not allowed
- all Linux capabilities are dropped and only `NET_BIND_SERVICE` is added
- the root filesystem of the container is read-only
- an `emptyDir` volume named `scratch` is mounted at `/scratch`, so that this is the only place the process can write to

The Pod must be Running.

## Hints

### Hint

Generate the Pod with `kubectl run ledger --image=busybox:1.36 --dry-run=client -o yaml -- sleep 86400` and edit the file. `securityContext` exists on two levels: the Pod (`spec.securityContext`) and the container.

### Hint

`runAsUser` and `runAsGroup` can be set on either level. `allowPrivilegeEscalation`, `readOnlyRootFilesystem` and `capabilities` exist only on the container. Capabilities are written without the `CAP_` prefix, as lists under `drop` and `add`.

### Hint

With a read-only root filesystem, every writable path must be a volume. Declare `volumes: [{name: scratch, emptyDir: {}}]` in the Pod spec and a matching `volumeMounts` entry with `mountPath: /scratch` in the container. Test with `kubectl -n ma-06 exec ledger -- sh -c 'id; touch /scratch/a; touch /a'`.

## Checks

- Pod ledger is Running with image busybox:1.36 in container ledger
- The container process runs as UID 2000 and GID 3000
- allowPrivilegeEscalation is false on container ledger
- All capabilities are dropped and only NET_BIND_SERVICE is added
- The root filesystem of container ledger is read-only
- Volume scratch is an emptyDir mounted at /scratch and the process can write there

## Solution

```bash
k -n ma-06 run ledger --image=busybox:1.36 --dry-run=client -o yaml -- sleep 86400 > ledger.yaml
vim ledger.yaml
```

The file after editing:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: ledger
  namespace: ma-06
spec:
  securityContext:
    runAsUser: 2000
    runAsGroup: 3000
  containers:
  - name: ledger
    image: busybox:1.36
    command: ["sleep", "86400"]
    securityContext:
      allowPrivilegeEscalation: false
      readOnlyRootFilesystem: true
      capabilities:
        drop: ["ALL"]
        add: ["NET_BIND_SERVICE"]
    volumeMounts:
    - name: scratch
      mountPath: /scratch
  volumes:
  - name: scratch
    emptyDir: {}
```

```bash
k apply -f ledger.yaml
k -n ma-06 exec ledger -- sh -c 'id; touch /scratch/a && echo scratch is writable; touch /a'
# uid=2000 gid=3000 groups=3000
# scratch is writable
# touch: /a: Read-only file system
```

Why it works: the security context tells the container runtime how to start the process. `runAsUser` and `runAsGroup` replace the user the image would use, which is root for busybox. `allowPrivilegeEscalation: false` stops the process from gaining more rights than it started with, for example through a setuid binary. Dropping `ALL` capabilities and adding one back leaves the process with exactly that one. `readOnlyRootFilesystem: true` mounts the image read-only; a volume is mounted on top of it and stays writable, and an `emptyDir` is created writable for every user, so UID 2000 can use it.
