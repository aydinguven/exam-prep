---
id: env-config-02
title: Add one config file next to the image's own
domain: environment
competency: env-config
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Configure a Pod to use a ConfigMap
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/
  - label: Volumes, using subPath
    url: https://kubernetes.io/docs/concepts/storage/volumes/#using-subpath
  - label: ConfigMaps
    url: https://kubernetes.io/docs/concepts/configuration/configmap/
---

## Task

On `cp1`, the file `/opt/ckad/env-config-02/health.conf` holds an extra nginx server block that answers health requests on port 8081. Work in namespace `env-config-02`.

1. Create a ConfigMap named `nginx-health` from that file. Its key must be named `health.conf` and hold the content of the file.
2. Create a Pod named `edge` with the image `nginx:1.27`, in which the value of that key appears as the file `/etc/nginx/conf.d/health.conf`. The file must come from the ConfigMap through a volume.

The image already ships a file `/etc/nginx/conf.d/default.conf`. It must stay where it is: your file is added next to it and does not replace the directory.

Do not change the file on `cp1`.

## Hints

### Hint

`kubectl create configmap <name> --from-file=<path>` stores a whole file under one key. The key is the file name unless you write `--from-file=<key>=<path>`.

### Hint

A ConfigMap volume mounted at `/etc/nginx/conf.d` replaces everything the image has in that directory, so `default.conf` would disappear. Start a throwaway Pod and look: `kubectl run tmp --rm -it --restart=Never --image=nginx:1.27 -- ls /etc/nginx/conf.d`.

### Hint

A `volumeMount` can mount a single file out of a volume. Set `mountPath` to the full file path `/etc/nginx/conf.d/health.conf` and `subPath` to the key `health.conf`. See `kubectl explain pod.spec.containers.volumeMounts.subPath`.

## Checks

- ConfigMap nginx-health has the key health.conf with the content of /opt/ckad/env-config-02/health.conf
- Pod edge is Running
- Pod edge has a volume from ConfigMap nginx-health
- /etc/nginx/conf.d/health.conf in the container has the content of the file on cp1
- The default.conf of the image is still there: /etc/nginx/conf.d lists default.conf and health.conf

## Solution

```bash
k -n env-config-02 create configmap nginx-health --from-file=/opt/ckad/env-config-02/health.conf
k -n env-config-02 describe configmap nginx-health

k -n env-config-02 run edge --image=nginx:1.27 --dry-run=client -o yaml > edge.yaml
vim edge.yaml
```

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: edge
  namespace: env-config-02
spec:
  containers:
  - name: edge
    image: nginx:1.27
    volumeMounts:
    - name: health
      mountPath: /etc/nginx/conf.d/health.conf
      subPath: health.conf
  volumes:
  - name: health
    configMap:
      name: nginx-health
```

```bash
k apply -f edge.yaml
k -n env-config-02 get pod edge
k -n env-config-02 exec edge -- ls /etc/nginx/conf.d          # default.conf  health.conf
k -n env-config-02 exec edge -- cat /etc/nginx/conf.d/health.conf
```

Why it works: `--from-file` with a plain path uses the file name as the key, so the ConfigMap gets the key `health.conf`. In a ConfigMap volume every key is a file. Mounting that volume on the directory `/etc/nginx/conf.d` would cover the directory of the image and hide `default.conf`. With `subPath: health.conf` the kubelet mounts only that one file of the volume onto the path given in `mountPath`, and the rest of the directory stays as the image built it. The price is that a `subPath` mount is a fixed copy: if the ConfigMap changes later, this file does not follow, and the Pod has to be recreated.
