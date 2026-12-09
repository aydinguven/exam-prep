---
id: ma-07
title: Build an image and export it as an archive
domain: design
competency: des-images
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Images
    url: https://kubernetes.io/docs/concepts/containers/images/
  - label: Containers
    url: https://kubernetes.io/docs/concepts/containers/
---

## Task

On `cp1`, the directory `/opt/ckad/ma-07/` holds a `Dockerfile` and the file it copies. Work as the user `ubuntu` with `podman`.

1. Build an image from that directory and name it `bookshelf:2.4`. Do not change the `Dockerfile`.
2. Save the image `bookshelf:2.4` to the file `/opt/ckad/ma-07/bookshelf.tar` in **Docker archive** format (not OCI).

## Hints

### Hint

`podman build -t <name>:<tag> <directory>` builds from the `Dockerfile` in that directory. `podman images` shows the result with the prefix `localhost/`.

### Hint

`podman save -o <file> <image>` writes an image to a tar file. `podman save --help` shows the `--format` option and which format is the default.

### Hint

The default format of `podman save` is `docker-archive`, so no `--format` option is needed: `podman save -o /opt/ckad/ma-07/bookshelf.tar bookshelf:2.4`. `tar -tf` on the result lists a `manifest.json`.

## Checks

- Image bookshelf:2.4 exists in the store of user ubuntu
- The image was built from the given Dockerfile (it starts httpd on port 8081)
- /opt/ckad/ma-07/bookshelf.tar is a Docker archive that holds bookshelf:2.4

## Solution

```bash
cd /opt/ckad/ma-07
cat Dockerfile
podman build -t bookshelf:2.4 .
podman images | grep bookshelf

podman save -o bookshelf.tar bookshelf:2.4
tar -tf bookshelf.tar
```

Why it works: `podman build` runs the instructions of the `Dockerfile` and stores the result under the name given with `-t`. A name without a registry is stored as `localhost/bookshelf:2.4`. `podman save` writes the image with all its layers into one tar file that can be copied to another machine and loaded there with `podman load`. Its default format is the Docker archive, which contains a `manifest.json` listing the image name; `--format oci-archive` would write an OCI layout with `index.json` instead. With `docker` the commands are `docker build -t bookshelf:2.4 .` and `docker save -o bookshelf.tar bookshelf:2.4`.
