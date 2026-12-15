---
id: des-images
title: Define, build and modify container images
domain: design
competency: des-images
order: 1
minutes: 23
---

## The idea

A container **image** is a read-only package: a stack of **layers** (files) plus a small **configuration** (environment variables, user, default command). A container is a running instance of an image.

An image name has three parts: `registry/repository:tag`, for example `docker.io/library/nginx:1.27`. Without a tag you get `latest`. A tag is only a name that points at an image, and several tags can point at the same one. An image you build yourself without a registry in its name is stored as `localhost/shop:1.0`.

A **Dockerfile** is the recipe: each line is an instruction, and `build` runs them from top to bottom. The exam offers `podman` and `docker`. They take the same commands, so everything below works with either word. The lab has `podman` only. The Dockerfile reference is not on kubernetes.io, so use `podman build --help` and learn the instructions below by heart.

## Read and write a Dockerfile

```dockerfile
FROM docker.io/library/busybox:1.36
LABEL team=shop
WORKDIR /app
COPY index.html /app/index.html
RUN chmod 644 /app/index.html
ENV APP_ENV=production
EXPOSE 8080
USER 10001
ENTRYPOINT ["httpd", "-f"]
CMD ["-p", "8080", "-h", "/app"]
```

| Instruction | What it does |
|---|---|
| `FROM` | The base image. Always the first instruction. |
| `LABEL` | Metadata as `key=value`. |
| `WORKDIR` | Working directory for the next instructions and for the container. |
| `COPY src dest` | Copies a file from the build directory into the image. `ADD` does the same and can also fetch a URL or unpack a local tar archive. Prefer `COPY`. |
| `ARG` | A variable that exists only during the build: `ARG VERSION=1.0`, then `$VERSION` in later lines. Override it with `--build-arg VERSION=2.0`. |
| `RUN` | Runs a command while building. The result becomes a layer. |
| `ENV` | Environment variable, present in every container of the image. |
| `EXPOSE` | Documents the port. It opens nothing. |
| `USER` | User for later `RUN` lines and for the container. Prefer a number. |
| `ENTRYPOINT` | The program that starts. |
| `CMD` | Default arguments for it, or the whole command if there is no `ENTRYPOINT`. |

`RUN`, `CMD` and `ENTRYPOINT` have two forms. The **exec form** is a JSON list, `CMD ["httpd", "-f"]`, and starts the program directly. The **shell form**, `CMD httpd -f`, wraps it in `sh -c`. Use the exec form for `ENTRYPOINT` and `CMD`: an `ENTRYPOINT` in shell form ignores `CMD` and the `args` of a Pod.

A **multi-stage build** has several `FROM` lines. Each one starts a new stage, and only the last stage becomes the image. Earlier stages build things, and the last one copies the results out of them, so compilers and sources stay out of the final image:

```dockerfile
FROM docker.io/library/busybox:1.36 AS build
ARG VERSION=1.0
RUN echo "shop $VERSION" > /index.html

FROM docker.io/library/busybox:1.36
COPY --from=build /index.html /app/index.html
CMD ["httpd", "-f", "-p", "8080", "-h", "/app"]
```

`AS build` names a stage, and `COPY --from=build` reads from it. `podman build --target build .` stops at that stage.

A comment is a line of its own that starts with `#`. Order matters: a `COPY` or `RUN` that comes after `USER 10001` runs as that user.

## ENTRYPOINT, CMD and the Pod

A Pod can replace both. The field names differ from the Dockerfile, which is a classic exam trap:

| Dockerfile | Pod field | `kubectl run` |
|---|---|---|
| `ENTRYPOINT` | `command` | `--command -- <cmd> <args>` |
| `CMD` | `args` | `-- <args>` |

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: shop
spec:
  containers:
  - name: shop
    image: busybox:1.36
    command: ["httpd", "-f"]             # replaces ENTRYPOINT
    args: ["-p", "9090", "-h", "/tmp"]   # replaces CMD
    env:
    - name: APP_ENV                      # overrides ENV from the image
      value: test
```

Set only `args` and the image's `ENTRYPOINT` still runs with your arguments. Set only `command` and the image's `CMD` is ignored as well.

## Build, tag, inspect, run

```bash
podman build -t shop:1.0 .                    # Dockerfile in the current directory
podman build -t shop:1.0 -f Dockerfile.dev .  # another file name
podman images                                 # shows localhost/shop  1.0
podman tag shop:1.0 shop:stable               # second name, same IMAGE ID
podman image inspect shop:1.0                 # JSON: Config.Env, User, Cmd, Labels
podman image inspect -f '{{.Config.User}}' shop:1.0

podman run --rm shop:1.0                      # foreground, removed when it exits
podman run -d --name shop -p 8080:8080 -e APP_ENV=test shop:1.0
podman logs shop
podman rm -f shop
podman rmi shop:stable                        # removes the name, not the other tag
```

To modify an image, edit the Dockerfile and build again under a new tag. A build never changes an existing image.

## Save, load, push

```bash
podman save -o shop.tar shop:1.0                           # docker-archive (default)
podman save --format oci-archive -o shop-oci.tar shop:1.0  # OCI archive
podman load -i shop.tar                                    # reads either format

podman tag shop:1.0 registry.example.com/team/shop:1.0
podman push registry.example.com/team/shop:1.0             # after podman login
```

A docker archive contains `manifest.json`, an OCI archive contains `index.json` and `oci-layout`. `tar -tf shop.tar` shows which one you have. `push` uploads to the registry named in the tag, which is how a cluster normally gets your image.

## Images in a Pod

`imagePullPolicy` decides when the kubelet on the node pulls:

| Value | Meaning | Default when |
|---|---|---|
| `IfNotPresent` | Pull only if the node does not have the image | the tag is anything but `latest` |
| `Always` | Ask the registry every time a container starts | the tag is `latest` or missing |
| `Never` | Use only what is already on the node | never |

An image can also be named by its digest instead of a tag: `nginx@sha256:<digest>`. That always means the same content, and the default policy is then `IfNotPresent`.

The lab has no registry, so the nodes cannot pull an image you built on `cp1`. That is why the image tasks here end at build, run or save, and never ask for a Pod with your own image.

## Exam traps

- `command` in a Pod is `ENTRYPOINT`, not `CMD`. If a container fails with "executable file not found", look at `command`: its first item must be a program, not an argument.
- `podman build -t shop:1.0` without the final `.` fails: the build directory is required.
- The default of `podman save` is the docker archive. Read whether the task asks for OCI.
- `USER app` (a name) breaks a Pod with `runAsNonRoot: true`, because the kubelet cannot verify a name. Use a number.
- After editing a Dockerfile, build with the tag the task asks for. The old tag still points at the old image.
- With `IfNotPresent`, new content pushed under an existing tag does not reach a node that already has that tag. Give a changed image a new tag.

## Find it in the docs

- [Images](https://kubernetes.io/docs/concepts/containers/images/) (names, `imagePullPolicy`)
- [Define a command and arguments for a container](https://kubernetes.io/docs/tasks/inject-data-application/define-command-argument-container/) (`command` and `args`)
- [Define environment variables for a container](https://kubernetes.io/docs/tasks/inject-data-application/define-environment-variable-container/)

## Try it

On `cp1`, as `ubuntu`:

```bash
mkdir ~/try-images && cd ~/try-images
echo "hello from try-shop" > index.html
cat > Dockerfile <<'EOF'
FROM docker.io/library/busybox:1.36
COPY index.html /www/index.html
ENV APP_ENV=test
USER 10001
ENTRYPOINT ["httpd", "-f"]
CMD ["-p", "8080", "-h", "/www"]
EOF
podman build -t try-shop:1.0 .
podman image inspect try-shop:1.0 | jq '.[0].Config'
podman run --rm --entrypoint cat try-shop:1.0 /www/index.html
podman save -o try-shop.tar try-shop:1.0 && tar -tf try-shop.tar
cd ~ && rm -rf ~/try-images && podman rmi try-shop:1.0

kubectl create namespace try-images
kubectl -n try-images run show --image=busybox:1.36 --restart=Never --command -- sh -c 'echo command replaced the entrypoint'
kubectl -n try-images wait --for=jsonpath='{.status.phase}'=Succeeded pod/show --timeout=60s
kubectl -n try-images logs show
kubectl -n try-images get pod show -o jsonpath='{.spec.containers[0].command}{" "}{.spec.containers[0].imagePullPolicy}{"\n"}'
kubectl delete namespace try-images
```

Then do the tasks for this topic.
