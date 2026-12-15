---
id: env-config
title: ConfigMaps
domain: environment
competency: env-config
order: 4
minutes: 23
---

## The idea

An image should be the same in test and in production. What differs is configuration, so Kubernetes keeps it outside the image. A **ConfigMap** is an object that holds configuration as key/value pairs: short values such as `LOG_LEVEL=info`, or whole files such as an `nginx.conf`. It lives in a namespace, and only Pods in that namespace can use it.

A container receives a ConfigMap in one of two ways: as **environment variables** or as **files in a volume**. ConfigMaps are for data that is not sensitive. Passwords and keys go into a Secret, which is consumed the same way.

## Create one

```bash
kubectl create configmap app-settings --from-literal=LOG_LEVEL=info --from-literal=CACHE_TTL=60
kubectl create configmap proxy-conf --from-file=nginx.conf             # key = file name
kubectl create configmap proxy-conf --from-file=site.conf=nginx.conf   # key = site.conf
kubectl create configmap app-env --from-env-file=app.env               # one key per KEY=value line

kubectl describe configmap app-settings                                # keys and values
```

`--from-file=app.env` stores the whole file under the single key `app.env`. `--from-env-file=app.env` reads the file line by line and makes one key per line. Both flags can be repeated. `--from-file=conf/` with a directory makes one key per file in it. An env file gets no quote handling: in `COLOR="blue"` the quotation marks become part of the value.

The object itself is short. Values are always strings, so numbers and booleans need quotes:

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-settings
data:
  LOG_LEVEL: info
  CACHE_TTL: "60"
  app.properties: |
    greeting=hello
    retries=3
```

## Consume it as environment variables

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: app
spec:
  containers:
  - name: app
    image: nginx:1.27
    env:
    - name: APP_LOG_LEVEL          # one key, under a name you choose
      valueFrom:
        configMapKeyRef:
          name: app-settings
          key: LOG_LEVEL
    envFrom:
    - prefix: CFG_                 # optional: CFG_LOG_LEVEL, CFG_CACHE_TTL
      configMapRef:                # every key becomes a variable
        name: app-settings
```

`envFrom` names each variable exactly like its key, with the `prefix` in front if you set one. When a task asks for a variable name that differs from the key, use `env` with `configMapKeyRef`.

For an existing Deployment there is a faster way that needs no editor:

```bash
kubectl set env deployment/web --from=configmap/app-settings                  # all keys
kubectl set env deployment/web --from=configmap/app-settings --keys=LOG_LEVEL --prefix=APP_
kubectl set env deployment/web --list                                         # what is set now
```

This does not write `envFrom`. It writes one `env` entry with `configMapKeyRef` per key and names the variable after the key in upper case, so the key `log.level` becomes `LOG_LEVEL`.

## Variables from the Pod itself

Some values are known only when the Pod runs: its name, its namespace, the node it landed on. `valueFrom` can read them from the Pod, with no ConfigMap involved. This is called the downward API.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: whoami
spec:
  containers:
  - name: app
    image: busybox:1.36
    command: ["sh", "-c", "echo $POD_NAME runs on $NODE_NAME; sleep 3600"]
    resources:
      limits:
        cpu: 200m
    env:
    - name: POD_NAME
      valueFrom:
        fieldRef:                      # a field of the Pod
          fieldPath: metadata.name
    - name: NODE_NAME
      valueFrom:
        fieldRef:
          fieldPath: spec.nodeName
    - name: CPU_LIMIT
      valueFrom:
        resourceFieldRef:              # a request or limit of a container
          containerName: app
          resource: limits.cpu
```

The paths to know for `fieldRef` are `metadata.name`, `metadata.namespace`, `spec.nodeName`, `spec.serviceAccountName` and `status.podIP`. `resourceFieldRef` takes `requests.cpu`, `limits.cpu`, `requests.memory` and `limits.memory`. No command generates these: type them into the YAML.

## Consume it as files

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: proxy
spec:
  containers:
  - name: nginx
    image: nginx:1.27
    volumeMounts:
    - name: settings
      mountPath: /etc/app                       # a directory
    - name: site
      mountPath: /etc/nginx/conf.d/site.conf    # one file
      subPath: site.conf                        # the key to take from the volume
  volumes:
  - name: settings
    configMap:
      name: app-settings
      items:                                    # optional: only these keys
      - key: app.properties
        path: conf/application.properties       # file name below the mount path
  - name: site
    configMap:
      name: proxy-conf
```

- Without `items`, every key becomes a file named like the key, and the value is its content.
- With `items`, only the listed keys appear, each at the `path` you give. Here the result is the single file `/etc/app/conf/application.properties`.
- A volume mounted on a directory **hides everything the image had there**. Mounting on `/etc/nginx/conf.d` would remove the image's `default.conf`.
- `subPath` mounts one file out of the volume onto the exact `mountPath`. The rest of the directory stays as the image built it.

Fastest route on the exam: `kubectl run proxy --image=nginx:1.27 --dry-run=client -o yaml > pod.yaml`, then add `volumes` and `volumeMounts`.

## What follows a change

| Consumed through | When the ConfigMap changes |
|---|---|
| `env`, `envFrom` | Nothing happens. Variables are fixed when the container starts. Run `kubectl rollout restart deployment/web`. |
| Volume | The kubelet rewrites the files, usually within a minute. The application has to read them again. |
| Volume with `subPath` | Never updated. Recreate the Pod. |

Two more fields are worth knowing:

- `immutable: true`, a top-level field next to `data`, makes the ConfigMap read-only. It cannot be switched off again: to change the data you delete and recreate the object, then restart the Pods.
- `optional: true` on a `configMapKeyRef`, a `configMapRef` or a `configMap` volume lets the Pod start although the ConfigMap or the key is missing. The variable or the file is then simply absent.

## When it goes wrong

| Symptom | Cause | Fix |
|---|---|---|
| Pod status `CreateContainerConfigError` | A ConfigMap or key named under `env` or `envFrom` does not exist | `kubectl describe pod` names it. Create it or correct the reference. |
| Pod stuck in `ContainerCreating`, event `MountVolume.SetUp failed` | The ConfigMap of a volume does not exist | Create it. The kubelet retries by itself. |
| Variable has the old value | Consumed through env, Pods not restarted | `kubectl rollout restart` |
| Files of the image are gone | Volume mounted over their directory | Mount the single file with `subPath` |

## Exam traps

- The ConfigMap must be in the **same namespace** as the Pod. Put `-n` on every command.
- Under `env` the field is `configMapKeyRef` (ConfigMap name and `key`). Under `envFrom` it is `configMapRef` (name only). In a volume it is `configMap.name`.
- `subPath` must equal the key (or the `path` from `items`), and `mountPath` is then the full file path, not the directory.
- `kubectl create configmap` fails if the object exists. To replace it: `kubectl create configmap app-settings --from-literal=LOG_LEVEL=warn --dry-run=client -o yaml | kubectl apply -f -`.
- A changed ConfigMap does not start a rollout. Check what a container really has with `kubectl exec deploy/web -- printenv LOG_LEVEL`.

## Find it in the docs

- [ConfigMaps](https://kubernetes.io/docs/concepts/configuration/configmap/)
- [Configure a Pod to use a ConfigMap](https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/)
- [Volumes: using subPath](https://kubernetes.io/docs/concepts/storage/volumes/#using-subpath)
- [kubectl create configmap](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/kubectl_create_configmap/)
- [kubectl set env](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_set/kubectl_set_env/)
- [Expose Pod information to containers through environment variables](https://kubernetes.io/docs/tasks/inject-data-application/environment-variable-expose-pod-information/)

## Try it

```bash
kubectl create namespace try-configmap
kubectl -n try-configmap create configmap demo --from-literal=COLOR=blue --from-literal=SIZE=large
kubectl -n try-configmap create deployment web --image=nginx:1.27
kubectl -n try-configmap set env deployment/web --from=configmap/demo --prefix=APP_
kubectl -n try-configmap rollout status deployment/web
kubectl -n try-configmap exec deploy/web -- printenv APP_COLOR APP_SIZE

kubectl -n try-configmap patch configmap demo -p '{"data":{"COLOR":"green"}}'
kubectl -n try-configmap exec deploy/web -- printenv APP_COLOR      # still blue
kubectl -n try-configmap rollout restart deployment/web
kubectl -n try-configmap rollout status deployment/web
kubectl -n try-configmap exec deploy/web -- printenv APP_COLOR      # green
kubectl delete namespace try-configmap
```

Then do the tasks for this topic.
