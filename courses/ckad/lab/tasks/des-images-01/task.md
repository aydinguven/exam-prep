---
id: des-images-01
title: Build, tag and export an image
domain: design
competency: des-images
host: cp1
minutes: 8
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

On `cp1`, the directory `/opt/ckad/des-images-01/` holds a `Dockerfile` and the file it copies. Work as the user `ubuntu` with `podman`.

1. Build an image from that directory and name it `greeter:1.0`.
2. Give the same image a second tag, `greeter:stable`.
3. Save the image `greeter:1.0` to the file `/opt/ckad/des-images-01/greeter.tar` in **OCI archive** format.

Do not change the `Dockerfile`.

## Hints

### Hint

`podman build -t <name>:<tag> <directory>` builds from the `Dockerfile` in that directory. `podman images` lists the result. A locally built image is shown with the prefix `localhost/`.

### Hint

`podman tag <existing> <new>` adds a name to an image. It does not copy anything: both names show the same IMAGE ID.

### Hint

`podman save` writes an image to a file. Its default format is the docker archive; `podman save --help` shows the `--format` option and the value for an OCI archive. `-o` names the output file.

## Checks

- Image greeter:1.0 exists in the store of user ubuntu
- Image greeter:stable is the same image as greeter:1.0
- The image was built from the given Dockerfile (it starts httpd on port 8080)
- /opt/ckad/des-images-01/greeter.tar is an OCI archive

## Solution

```bash
cd /opt/ckad/des-images-01
cat Dockerfile
podman build -t greeter:1.0 .
podman tag greeter:1.0 greeter:stable
podman images | grep greeter

podman save --format oci-archive -o greeter.tar greeter:1.0
tar -tf greeter.tar | head
```

Why it works: `podman build` runs the instructions in the `Dockerfile` and stores the result under the name given with `-t`; without a registry in the name it becomes `localhost/greeter:1.0`. A tag is only a name pointing at an image, so `podman tag` makes `greeter:stable` point at the same IMAGE ID. `podman save` exports the image and all its layers into one tar file that can be copied to another machine and loaded there with `podman load`. An OCI archive contains `index.json` and an `oci-layout` file; the default docker archive contains `manifest.json` instead. With `docker` the build and tag commands are identical.
