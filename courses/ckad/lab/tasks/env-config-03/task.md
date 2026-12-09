---
id: env-config-03
title: Selected keys as files, and a variable that does not follow
domain: environment
competency: env-config
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Configure a Pod to use a ConfigMap
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/
  - label: ConfigMaps
    url: https://kubernetes.io/docs/concepts/configuration/configmap/
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
---

## Task

In namespace `env-config-03` the ConfigMap `api-settings` has four keys: `log_level`, `app.properties`, `limits.conf` and `notes.txt`. The Deployment `api` (2 replicas, container `api`) reads the key `log_level` into the environment variable `LOG_LEVEL`.

1. Mount the ConfigMap `api-settings` into the container of Deployment `api` at `/etc/api`, so that exactly these two files exist there:
   - `/etc/api/application.properties` with the value of the key `app.properties`
   - `/etc/api/limits/default.conf` with the value of the key `limits.conf`

   No other key of the ConfigMap may show up under `/etc/api`.
2. Change the value of the key `log_level` in the ConfigMap from `debug` to `warn`. The running containers of `api` must see `LOG_LEVEL=warn`, and the variable must still be read from the ConfigMap.

Do not remove or rename keys of the ConfigMap. When you finish, both replicas must be ready.

## Hints

### Hint

A ConfigMap volume normally creates one file per key, named like the key. The `items` list of the volume changes that: only the listed keys are projected, each to the `path` you give. A `path` may contain a subdirectory. See `kubectl explain deployment.spec.template.spec.volumes.configMap.items`.

### Hint

Change the value with `kubectl edit configmap api-settings`, then look at what a container has: `kubectl exec deploy/api -- printenv LOG_LEVEL`. Environment variables are read once, when the container starts.

### Hint

Pods that are already running keep their old environment. `kubectl rollout restart deployment/api` replaces them with new Pods that read the ConfigMap again. Wait with `kubectl rollout status deployment/api`.

## Checks

- ConfigMap api-settings has log_level warn and its other three keys unchanged
- Deployment api mounts ConfigMap api-settings and has 2 updated, ready replicas
- /etc/api/application.properties in the container holds the value of key app.properties
- /etc/api/limits/default.conf in the container holds the value of key limits.conf
- No other key is projected: /etc/api lists only application.properties and limits
- LOG_LEVEL is still read from key log_level of the ConfigMap and a running container sees warn

## Solution

Add the volume and the mount with `k -n env-config-03 edit deployment api`. These are the lines to add, shown in their place:

```yaml
spec:
  template:
    spec:
      containers:
      - name: api
        volumeMounts:
        - name: settings
          mountPath: /etc/api
      volumes:
      - name: settings
        configMap:
          name: api-settings
          items:
          - key: app.properties
            path: application.properties
          - key: limits.conf
            path: limits/default.conf
```

```bash
k -n env-config-03 rollout status deployment/api
k -n env-config-03 exec deploy/api -- ls /etc/api /etc/api/limits

k -n env-config-03 patch configmap api-settings -p '{"data":{"log_level":"warn"}}'
k -n env-config-03 exec deploy/api -- printenv LOG_LEVEL      # still debug

k -n env-config-03 rollout restart deployment/api
k -n env-config-03 rollout status deployment/api
k -n env-config-03 exec deploy/api -- printenv LOG_LEVEL      # warn
```

Why it works: with `items`, a ConfigMap volume projects only the keys you list, and `path` is the file name relative to the mount point, so `limits/default.conf` creates the subdirectory. The keys `log_level` and `notes.txt` are not listed and therefore get no file. The value of `LOG_LEVEL` is copied into the container when it starts, so changing the ConfigMap does nothing to Pods that already run. `kubectl rollout restart` changes an annotation in the Pod template, the Deployment replaces its Pods, and the new containers read `warn`. If you change the ConfigMap first and add the volume afterwards, the rollout caused by the new volume picks up the value as well. Files in the volume are different: the kubelet refreshes them by itself, usually within a minute.
