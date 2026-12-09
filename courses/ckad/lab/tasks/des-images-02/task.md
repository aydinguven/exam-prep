---
id: des-images-02
title: Change a Dockerfile and build a new version
domain: design
competency: des-images
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Images
    url: https://kubernetes.io/docs/concepts/containers/images/
  - label: Define environment variables for a container
    url: https://kubernetes.io/docs/tasks/inject-data-application/define-environment-variable-container/
  - label: Security context (runAsUser and the image's USER)
    url: https://kubernetes.io/docs/tasks/configure-pod-container/security-context/
---

## Task

On `cp1`, the directory `/opt/ckad/des-images-02/` holds the `Dockerfile` of version 1.0 of a small web image and the file it copies. Work as the user `ubuntu` with `podman`.

Version 2.0 needs three changes. Edit the `Dockerfile` so that the image:

1. has the environment variable `APP_ENV` set to `production` (it is `development` now),
2. runs its process as the numeric user ID `10001` (only the UID: no user name and no group),
3. carries the label `team` with the value `payments`.

Then build the image from that directory and name it `stockapi:2.0`.

Keep the base image, the copied file, the working directory and the command as they are.

## Hints

### Hint

Three instructions do the work: `ENV`, `USER` and `LABEL`. `ENV` and `LABEL` take `key=value`. `USER` takes a name or a number; a number does not have to exist in the image's `/etc/passwd`.

### Hint

`APP_ENV` already has an `ENV` line: change its value instead of adding a second one. Put `USER` after the `COPY` line, so that the file is still copied by root and only the running process is unprivileged. The port is 8080, which a non-root user may open.

### Hint

Build with `podman build -t stockapi:2.0 /opt/ckad/des-images-02`. Then read the result: `podman image inspect stockapi:2.0 | jq '.[0].Config'` shows `Env`, `User`, `Labels` and `Cmd`.

## Checks

- Image stockapi:2.0 exists in the store of user ubuntu
- The image sets APP_ENV to production
- The image runs as user 10001
- The image has the label team=payments
- The image still starts httpd on port 8080 from /srv/www

## Solution

```bash
cd /opt/ckad/des-images-02
cat Dockerfile
vim Dockerfile
```

The `Dockerfile` after the change:

```dockerfile
FROM docker.io/library/busybox:1.36
LABEL team=payments
WORKDIR /srv/www
COPY index.html /srv/www/index.html
ENV APP_ENV=production
EXPOSE 8080
USER 10001
CMD ["httpd", "-f", "-p", "8080", "-h", "/srv/www"]
```

```bash
podman build -t stockapi:2.0 .
podman image inspect stockapi:2.0 | jq '.[0].Config | {Env, User, Labels, Cmd}'
```

Why it works: every instruction in a Dockerfile either adds a layer of files (`COPY`, `RUN`) or changes the image's configuration (`ENV`, `USER`, `LABEL`, `EXPOSE`, `CMD`). The configuration is stored next to the layers and is what `podman image inspect` prints under `Config`. `USER 10001` makes every later `RUN` instruction and the container's main process run with that UID, which is what a Pod with `runAsNonRoot: true` requires: the kubelet can only prove a user is not root when it is a number. A build never changes an existing image, it creates a new one, so the new tag `stockapi:2.0` is the only thing that points at the result. With `docker` the commands are the same.
