---
id: env-security
title: SecurityContexts and capabilities
domain: environment
competency: env-security
order: 8
minutes: 20
---

## The idea

A container is an ordinary Linux process on the node. By default it runs as the user the image says, very often root (UID 0), with a set of root powers and a writable filesystem. A **securityContext** tells the kubelet to start it with less: another user, fewer powers, a read-only filesystem.

There are two places for it. `spec.securityContext` on the Pod applies to all containers. `securityContext` on a container applies to that container and wins where both set the same field. Some fields exist in only one of the two places.

| Field | Pod | Container | Meaning |
|---|---|---|---|
| `runAsUser`, `runAsGroup` | yes | yes | UID and primary GID of the process |
| `runAsNonRoot` | yes | yes | Refuse to start the container if its user would be 0 |
| `seccompProfile` | yes | yes | Filter for system calls; `type: RuntimeDefault` is the usual value |
| `fsGroup`, `supplementalGroups` | yes | no | Extra groups; `fsGroup` also becomes the group owner of volumes |
| `allowPrivilegeEscalation` | no | yes | `false`: the process can never gain more privileges than it starts with |
| `readOnlyRootFilesystem` | no | yes | `true`: the image's filesystem cannot be written to |
| `capabilities` | no | yes | Add or drop single root powers |
| `privileged` | no | yes | `true`: almost everything root can do on the node. Avoid |

`kubectl explain pod.spec.securityContext` and `kubectl explain pod.spec.containers.securityContext` print the two lists. `kubectl run` has no flags for these fields (only `--privileged`), so generate the Pod and edit it:

```bash
kubectl run worker --image=busybox:1.36 --dry-run=client -o yaml --command -- sleep 3600 > pod.yaml
```

## User, group and volumes

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: worker
spec:
  securityContext:
    runAsUser: 1000            # every container runs as UID 1000
    runAsGroup: 3000           # primary group; without it the group is 0
    fsGroup: 2000              # volumes are group-owned by 2000, processes are members
  containers:
  - name: worker
    image: busybox:1.36
    command: ["sleep", "3600"]
    volumeMounts:
    - name: data
      mountPath: /data
  volumes:
  - name: data
    emptyDir: {}
```

```bash
kubectl exec worker -- id                 # uid=1000 gid=3000 groups=2000,3000
kubectl exec worker -- ls -ld /data       # group 2000, with the setgid bit
```

`fsGroup` is what lets a non-root process write to a volume: the kubelet changes the volume's group when it mounts it, and new files inherit that group.

## Harden a container

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: hardened
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 10001
    seccompProfile:
      type: RuntimeDefault
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "3600"]
    securityContext:
      allowPrivilegeEscalation: false
      readOnlyRootFilesystem: true
      capabilities:
        drop: ["ALL"]
    volumeMounts:
    - name: tmp
      mountPath: /tmp            # the one place this app may write
  volumes:
  - name: tmp
    emptyDir: {}
```

**Capabilities** split root's power into pieces: `NET_BIND_SERVICE` (bind a port below 1024), `NET_ADMIN` (change network settings), `SYS_TIME` (set the clock) and more. A root container gets a default set. The safe pattern is to drop `ALL` and add back the few the application needs:

`capabilities: {drop: ["ALL"], add: ["NET_BIND_SERVICE"]}`

Write the names without the `CAP_` prefix that Linux documentation uses. Added capabilities take effect for a process that runs as root; a non-root process holds none.

**Read-only root filesystem**: most applications write somewhere (a temp directory, a cache, a pid file). Find the paths in the error in `kubectl logs` and mount an `emptyDir` at each of them. A volume is a separate mount and stays writable.

## When runAsNonRoot stops a Pod

`runAsNonRoot: true` changes nothing about the user. It makes the kubelet check the user before it starts the container.

| Symptom | Cause | Fix |
|---|---|---|
| `CreateContainerConfigError`, event "container has runAsNonRoot and image will run as root" | No `runAsUser` set and the image starts as root | Set `runAsUser` to a number other than 0 that the application can run as |
| `CreateContainerConfigError`, event "image has non-numeric user (app), cannot verify user is non-root" | The image says `USER app`, a name | Set `runAsUser` to that user's number |
| `CrashLoopBackOff`, logs say `Read-only file system` | `readOnlyRootFilesystem: true` and the app writes to its own filesystem | Mount an `emptyDir` at that path |

In the first two cases the container never started, so there are no logs: read the events with `kubectl describe pod`.

## Verify from inside

```bash
kubectl exec hardened -- id                          # uid, gid, groups
kubectl exec hardened -- touch /probe                # Read-only file system
kubectl exec hardened -- touch /tmp/probe            # works
kubectl exec hardened -- grep Cap /proc/1/status     # CapEff: effective, CapBnd: upper limit
```

`CapEff: 0000000000000000` means no capabilities at all. A root container with only `NET_BIND_SERVICE` shows `0000000000000400`.

## Pod Security Standards

The Pod Security Standards define three levels, `privileged`, `baseline` and `restricted`, and a namespace enforces one with the label `pod-security.kubernetes.io/enforce=<level>`. Under `restricted` a Pod is only admitted with `runAsNonRoot: true`, `allowPrivilegeEscalation: false`, `capabilities.drop: ["ALL"]` and a seccomp profile, so the error at creation tells you which of these fields to add.

## Exam traps

- `fsGroup` under a container, or `capabilities` under the Pod: the API server rejects the manifest with `unknown field`. Check with `kubectl explain`.
- `CAP_NET_ADMIN` instead of `NET_ADMIN`: the API server accepts it, but the container does not get the capability.
- `runAsUser: 0` together with `runAsNonRoot: true` fails the same way as no user at all.
- `privileged: true` cannot be combined with `allowPrivilegeEscalation: false`.
- A securityContext on a running Pod cannot be edited. Change the Deployment's template, or delete and recreate the Pod (`kubectl replace --force -f pod.yaml`).

## Find it in the docs

- [Configure a Security Context for a Pod or Container](https://kubernetes.io/docs/tasks/configure-pod-container/security-context/) (every field with an example)
- [Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/)
- [Volumes: emptyDir](https://kubernetes.io/docs/concepts/storage/volumes/#emptydir)

## Try it

```bash
kubectl create namespace try-sec

cat <<EOF | kubectl -n try-sec apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: hardened
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 10001
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "3600"]
    securityContext:
      allowPrivilegeEscalation: false
      readOnlyRootFilesystem: true
      capabilities:
        drop: ["ALL"]
    volumeMounts:
    - name: tmp
      mountPath: /tmp
  volumes:
  - name: tmp
    emptyDir: {}
EOF

kubectl -n try-sec wait --for=condition=Ready pod/hardened --timeout=60s
kubectl -n try-sec exec hardened -- id
kubectl -n try-sec exec hardened -- touch /probe                 # Read-only file system
kubectl -n try-sec exec hardened -- touch /tmp/probe             # works
kubectl -n try-sec exec hardened -- grep Cap /proc/1/status

kubectl -n try-sec run rootless --image=busybox:1.36 --overrides='{"spec":{"securityContext":{"runAsNonRoot":true}}}' -- sleep 3600
kubectl -n try-sec get pod rootless              # CreateContainerConfigError after a few seconds
kubectl -n try-sec describe pod rootless | tail -n 5

kubectl delete namespace try-sec
```

Then do the tasks for this topic.
