---
id: mb-07
title: Render a status page with an init container
domain: design
competency: des-multi
host: cp1
minutes: 6
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Init Containers
    url: https://kubernetes.io/docs/concepts/workloads/pods/init-containers/
  - label: Volumes (emptyDir)
    url: https://kubernetes.io/docs/concepts/storage/volumes/#emptydir
  - label: Configure Pod initialization
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-initialization/
---

## Task

In namespace `mb-07`, create a Pod named `depot-board`:

- a volume named `board` of type `emptyDir`
- an init container named `render`, image `busybox:1.36`, that mounts `board` at `/out` and writes exactly one line into the file `/out/status.txt`:

  ```
  depot hamburg-3 open, 14 bays free
  ```

- a container named `web`, image `nginx:1.27`, that mounts `board` read-only at `/usr/share/nginx/html`

When you finish, the Pod must be running, and `http://localhost/status.txt` requested from inside the Pod must return that line.

## Hints

### Hint

Start from `kubectl -n mb-07 run depot-board --image=nginx:1.27 --dry-run=client -o yaml > board.yaml` and rename the container to `web`. The init container goes into a list `initContainers` next to `containers`, with the same fields as a normal container.

### Hint

The volume is declared once under `spec.volumes` and mounted in both containers through `volumeMounts`, each with its own `mountPath`. A mount becomes read-only with `readOnly: true` on the mount.

### Hint

Run the write through a shell: `command: ["sh", "-c", "echo 'depot hamburg-3 open, 14 bays free' > /out/status.txt"]`. Test with `kubectl -n mb-07 exec depot-board -c web -- curl -s http://localhost/status.txt`.

## Checks

- Pod depot-board has the init container render with image busybox:1.36, mounting volume board at /out
- Volume board is an emptyDir, mounted read-only at /usr/share/nginx/html in container web with image nginx:1.27
- Init container render completed and container web is ready
- Inside the Pod, http://localhost/status.txt returns exactly the line depot hamburg-3 open, 14 bays free

## Solution

```bash
k -n mb-07 run depot-board --image=nginx:1.27 --dry-run=client -o yaml > board.yaml
vim board.yaml
```

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: depot-board
  namespace: mb-07
spec:
  volumes:
  - name: board
    emptyDir: {}
  initContainers:
  - name: render
    image: busybox:1.36
    command: ["sh", "-c", "echo 'depot hamburg-3 open, 14 bays free' > /out/status.txt"]
    volumeMounts:
    - name: board
      mountPath: /out
  containers:
  - name: web
    image: nginx:1.27
    volumeMounts:
    - name: board
      mountPath: /usr/share/nginx/html
      readOnly: true
```

```bash
k apply -f board.yaml
k -n mb-07 get pod depot-board -w          # Init:0/1, PodInitializing, Running
k -n mb-07 exec depot-board -c web -- curl -s http://localhost/status.txt
```

Why it works: init containers run one after the other, each to completion, before any regular container starts. `render` therefore has written `status.txt` into the `emptyDir` before nginx starts. An `emptyDir` lives as long as the Pod, and every container that mounts it sees the same files, so nginx serves the file from its document root. The volume hides the image's own `index.html`, which is fine because only `status.txt` is asked for. `readOnly: true` on the mount keeps the web server from changing what the init container produced. The check runs `curl` in container `web`, because `exec` needs a running container and the init container has already exited.
