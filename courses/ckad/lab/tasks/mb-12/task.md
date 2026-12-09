---
id: mb-12
title: Build a label printer image that runs as non-root
domain: design
competency: des-images
host: cp1
minutes: 5
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Images
    url: https://kubernetes.io/docs/concepts/containers/images/
  - label: Configure a security context for a Pod or container
    url: https://kubernetes.io/docs/tasks/configure-pod-container/security-context/
---

## Task

On `cp1`, the directory `/opt/ckad/mb-12/` holds the `Dockerfile` of the depot's label printer service and the file it copies. Work as the user `ubuntu` with `podman`.

1. Edit the `Dockerfile` so that the image:
   - runs its process as the numeric user ID `2400` (only the UID: no user name and no group),
   - carries the label `component` with the value `label-printer`.
2. Build the image from that directory and name it `labelprinter:3.1`.

Keep the base image, the copied file, the working directory and the command as they are.

## Hints

### Hint

Two Dockerfile instructions do the work. One sets the user that the container's process runs as, the other adds metadata as `key=value`.

### Hint

The instructions are `USER` and `LABEL`. `USER` accepts a number that does not exist in the image's `/etc/passwd`. Put it after the `COPY` line so that the file is still copied as root.

### Hint

`podman build -t labelprinter:3.1 /opt/ckad/mb-12` builds it. `podman image inspect labelprinter:3.1 | jq '.[0].Config'` shows `User`, `Labels` and `Cmd` of the result.

## Checks

- Image labelprinter:3.1 exists in the store of user ubuntu
- The image runs as user 2400
- The image has the label component=label-printer
- The image still starts httpd on port 8090 from /srv/labels

## Solution

```bash
cd /opt/ckad/mb-12
cat Dockerfile
vim Dockerfile
```

The `Dockerfile` after the change:

```dockerfile
FROM docker.io/library/busybox:1.36
LABEL component=label-printer
WORKDIR /srv/labels
COPY sample-label.txt /srv/labels/index.html
EXPOSE 8090
USER 2400
CMD ["httpd", "-f", "-p", "8090", "-h", "/srv/labels"]
```

```bash
podman build -t labelprinter:3.1 .
podman image inspect labelprinter:3.1 | jq '.[0].Config | {User, Labels, Cmd}'
```

Why it works: `USER` and `LABEL` change the image's configuration, not its files. `USER 2400` makes the container's main process, and every `RUN` after it, run with that UID; a Pod with `runAsNonRoot: true` accepts such an image because the kubelet can see that a numeric user is not 0. The port 8090 is above 1024, so an unprivileged process may open it. `LABEL` stores a key and value that `podman image inspect` shows under `Labels`. A name without a registry is stored as `localhost/labelprinter:3.1`. With `docker` the commands are the same.
