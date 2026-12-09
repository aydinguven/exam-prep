---
id: env-security-02
title: Harden a container without breaking it
domain: environment
competency: env-security
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Configure a Security Context for a Pod or Container
    url: https://kubernetes.io/docs/tasks/configure-pod-container/security-context/
  - label: Volumes (emptyDir)
    url: https://kubernetes.io/docs/concepts/storage/volumes/#emptydir
  - label: Pod Security Standards
    url: https://kubernetes.io/docs/concepts/security/pod-security-standards/
---

## Task

Deployment `storefront` in namespace `env-security-02` runs 2 replicas of a small web server in a container named `web`. A security review asks for these changes to that container:

1. The process must not be able to gain more privileges than it starts with (`allowPrivilegeEscalation`).
2. Drop `ALL` Linux capabilities and add back exactly one, `NET_BIND_SERVICE`, because the server listens on port 80.
3. Make the root filesystem read-only.

The server writes to two directories when it starts, `/var/www` and `/tmp`. Give it an `emptyDir` volume at each of the two paths so that it still starts.

Do not change the image, the command or the readiness probe. When you finish, both replicas must be Ready.

## Hints

### Hint

All three settings are fields of the container's `securityContext` (not the Pod's). `kubectl explain deployment.spec.template.spec.containers.securityContext` lists them. `kubectl -n env-security-02 edit deployment storefront` is the quickest way in.

### Hint

Capabilities are written without the `CAP_` prefix, as two lists:

```yaml
capabilities:
  drop: ["ALL"]
  add: ["NET_BIND_SERVICE"]
```

### Hint

After `readOnlyRootFilesystem: true` the new Pods crash until the two paths are writable again: `kubectl logs` shows `Read-only file system`. Add two volumes with `emptyDir: {}` under `spec.template.spec.volumes` and mount them in the container at `/var/www` and `/tmp`.

## Checks

- Container web sets allowPrivilegeEscalation to false
- Container web drops ALL capabilities and adds back only NET_BIND_SERVICE
- Container web sets readOnlyRootFilesystem to true
- The volume mounted at /var/www in container web is an emptyDir
- The volume mounted at /tmp in container web is an emptyDir
- Both replicas are updated and Ready, and a write to the root filesystem of a Pod is refused

## Solution

Either add the fields with `k -n env-security-02 edit deployment storefront`, or save them as a patch in `harden.yaml`:

```yaml
spec:
  template:
    spec:
      containers:
      - name: web
        securityContext:
          allowPrivilegeEscalation: false
          readOnlyRootFilesystem: true
          capabilities:
            drop: ["ALL"]
            add: ["NET_BIND_SERVICE"]
        volumeMounts:
        - name: www
          mountPath: /var/www
        - name: tmp
          mountPath: /tmp
      volumes:
      - name: www
        emptyDir: {}
      - name: tmp
        emptyDir: {}
```

```bash
k -n env-security-02 patch deployment storefront --patch-file harden.yaml
k -n env-security-02 rollout status deployment/storefront
k -n env-security-02 exec deploy/storefront -- touch /etc/x              # Read-only file system
k -n env-security-02 exec deploy/storefront -- touch /tmp/x              # works
k -n env-security-02 exec deploy/storefront -- grep Cap /proc/1/status   # CapEff: 0000000000000400
```

Why it works: `readOnlyRootFilesystem: true` mounts the image's filesystem read-only, so nothing in the container can change binaries or configuration. A volume is a separate mount and stays writable, which is why an `emptyDir` at each path the application writes to is the standard companion of this setting. `capabilities.drop: ["ALL"]` takes away every piece of root's power, and `add` returns the single one for binding a port below 1024; the value `0000000000000400` in `/proc/1/status` is exactly that one bit. `allowPrivilegeEscalation: false` stops a process from gaining privileges through setuid binaries or file capabilities. Without the two volumes the start command fails on its first write, the container restarts, the readiness probe never succeeds, and the rollout keeps the old Pods serving.
