---
id: des-images-03
title: Build, run once and export an image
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
  - label: Define a command and arguments for a container
    url: https://kubernetes.io/docs/tasks/inject-data-application/define-command-argument-container/
  - label: Define environment variables for a container
    url: https://kubernetes.io/docs/tasks/inject-data-application/define-environment-variable-container/
---

## Task

On `cp1`, the directory `/opt/ckad/des-images-03/` holds a `Dockerfile`. A container made from it prints one line and exits. Work as the user `ubuntu` with `podman`.

1. Build an image from that directory and name it `regionping:1.0`.
2. Run a container from the image with the environment variable `REGION` set to `eu-north`. Save what the container prints to the file `/opt/ckad/des-images-03/output.txt`. The file must contain only that one line.
3. Export the image `regionping:1.0` to the file `/opt/ckad/des-images-03/regionping.tar` in **docker archive** format.

Do not change the `Dockerfile`.

## Hints

### Hint

Read the `Dockerfile` first. It gives `REGION` a default value with `ENV`, and its `CMD` prints a line that contains the variable. A value given when the container starts wins over the default in the image.

### Hint

`podman run -e NAME=value <image>` sets an environment variable for that one container. The container's output arrives on your terminal, so the shell can redirect it to a file with `>`. Add `--rm` so the stopped container does not stay behind.

### Hint

`podman save -o <file> <image>` writes the docker archive format unless you ask for another one with `--format`. If you save a second time, remove the old file first. `tar -tf regionping.tar` lists a `manifest.json` in a docker archive.

## Checks

- Image regionping:1.0 exists in the store of user ubuntu
- The image was built from the given Dockerfile (its default REGION is unset)
- /opt/ckad/des-images-03/output.txt holds the line the container prints with REGION=eu-north
- /opt/ckad/des-images-03/regionping.tar is a docker archive of regionping:1.0

## Solution

```bash
cd /opt/ckad/des-images-03
cat Dockerfile
podman build -t regionping:1.0 .

podman run --rm regionping:1.0                        # regionping:unset:ok
podman run --rm -e REGION=eu-north regionping:1.0 > output.txt
cat output.txt                                        # regionping:eu-north:ok

podman save -o regionping.tar regionping:1.0
tar -xOf regionping.tar manifest.json | jq '.[0].RepoTags'
```

Why it works: `ENV REGION=unset` stores a default in the image's configuration, and `CMD` stores the default command, a shell that expands `${REGION}` when the container starts. `podman run -e` puts a value in the environment of that one container, which overrides the image's default without changing the image; in a Pod the `env` list of a container does the same. The container writes to its standard output, `podman run` passes that through, and the redirect puts it in the file. `podman save` packs the image, all its layers and its name into one tar file; the default docker archive format records the name in `manifest.json` as `localhost/regionping:1.0`, which is what `podman load -i regionping.tar` restores on another machine. With `docker` the three commands are the same.
