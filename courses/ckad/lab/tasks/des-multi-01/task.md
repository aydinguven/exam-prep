---
id: des-multi-01
title: Prepare the page before the web server starts
domain: design
competency: des-multi
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Init containers
    url: https://kubernetes.io/docs/concepts/workloads/pods/init-containers/
  - label: Configure Pod initialization
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-initialization/
  - label: Volumes (emptyDir)
    url: https://kubernetes.io/docs/concepts/storage/volumes/#emptydir
---

## Task

In namespace `des-multi-01`, create a Pod named `landing` in which a helper writes the web page before the web server starts.

1. The Pod has a volume named `site` of type `emptyDir`.
2. An init container named `fetch`, image `busybox:1.36`, mounts `site` at `/work` and runs this command:

   ```
   sh -c 'echo "hello from the init container" > /work/index.html'
   ```

3. The main container is named `web`, uses image `nginx:1.27` and mounts `site` at `/usr/share/nginx/html`.

When you finish, the Pod must be running and nginx must answer on port `80` with the line written by `fetch`.

## Hints

### Hint

There is no imperative command that adds a second container. Generate a Pod with `kubectl run landing --image=nginx:1.27 --dry-run=client -o yaml > landing.yaml` and edit the file. Note that `kubectl run` names the container after the Pod, so rename it to `web`.

### Hint

Init containers are a list called `initContainers` at the same level as `containers`. Each entry has the same fields as a normal container: `name`, `image`, `command`, `volumeMounts`.

### Hint

The volume is declared once under `spec.volumes` (`emptyDir: {}`) and mounted twice, at a different path in each container. In YAML the command is easiest as a list: `command: ["sh", "-c", "echo \"hello from the init container\" > /work/index.html"]`.

## Checks

- Pod landing has the init container fetch with image busybox:1.36
- Init container fetch ran to completion
- Volume site is an emptyDir mounted at /work in fetch and at /usr/share/nginx/html in web
- Container web runs nginx:1.27 and is ready
- A client Pod gets the line "hello from the init container" from Pod landing on port 80

## Solution

```bash
k -n des-multi-01 run landing --image=nginx:1.27 --dry-run=client -o yaml > landing.yaml
vim landing.yaml
```

Edit the file until it looks like this:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: landing
  namespace: des-multi-01
spec:
  volumes:
  - name: site
    emptyDir: {}
  initContainers:
  - name: fetch
    image: busybox:1.36
    command: ["sh", "-c", "echo \"hello from the init container\" > /work/index.html"]
    volumeMounts:
    - name: site
      mountPath: /work
  containers:
  - name: web
    image: nginx:1.27
    volumeMounts:
    - name: site
      mountPath: /usr/share/nginx/html
```

```bash
k apply -f landing.yaml
k -n des-multi-01 get pod landing -o wide          # Init:0/1, then Running 1/1; note the IP
k -n des-multi-01 describe pod landing             # Init Containers: fetch, State Terminated, Reason Completed
k -n des-multi-01 run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://<pod-ip>
```

Why it works: the kubelet runs every init container to completion, in order, before it starts the containers under `containers`. `fetch` and `web` have separate filesystems, so the file has to travel through a volume that both mount: an `emptyDir` is created empty when the Pod is assigned to a node and lives as long as the Pod. `fetch` sees it as `/work`, nginx sees the same directory as its document root, so by the time nginx starts the page is already there.
