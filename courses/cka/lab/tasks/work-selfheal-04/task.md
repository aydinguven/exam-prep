---
id: work-selfheal-04
title: A StatefulSet with its own volume per Pod
domain: workloads
competency: work-selfheal
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
docs:
  - label: StatefulSets
    url: https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/
  - label: StatefulSet basics
    url: https://kubernetes.io/docs/tutorials/stateful-application/basic-stateful-set/
---

## Task

A cache must run as two Pods with stable names, each with storage of its own that survives a restart of the Pod.

In namespace `work-selfheal-04` create:

1. A headless Service named `cache` that selects Pods labelled `app=cache` and has port `6379`.
2. A StatefulSet named `cache` with `2` replicas, image `redis:7`, Pods labelled `app=cache`, governed by the Service `cache`.
3. Each Pod gets its own PersistentVolumeClaim from a claim template named `data`: StorageClass `local-path`, access mode `ReadWriteOnce`, `100Mi`, mounted at `/data`.

## Hints

### Hint

There is no `kubectl create statefulset`. Generate a Deployment with `--dry-run=client -o yaml`, change `kind` to `StatefulSet`, remove `strategy`, and add `serviceName`.

### Hint

A headless Service is a normal Service with `clusterIP: None`. `kubectl -n work-selfheal-04 create service clusterip cache --clusterip=None --tcp=6379` creates one with the selector `app=cache`.

### Hint

`volumeClaimTemplates` is a list under `spec` of the StatefulSet, next to `template`. Each entry has `metadata.name` and a `spec` like that of a PersistentVolumeClaim. The container mounts it by that name under `volumeMounts`. Copy the example from the docs page "StatefulSets".

## Checks

- Service cache is headless and selects app=cache
- StatefulSet cache has serviceName cache, 2 replicas and image redis:7
- The claim template data asks StorageClass local-path for 100Mi
- The container mounts the volume data at /data
- Pods cache-0 and cache-1 are ready
- PersistentVolumeClaims data-cache-0 and data-cache-1 are Bound

## Solution

```yaml
apiVersion: v1
kind: Service
metadata:
  name: cache
  namespace: work-selfheal-04
spec:
  clusterIP: None
  selector:
    app: cache
  ports:
  - port: 6379
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: cache
  namespace: work-selfheal-04
spec:
  serviceName: cache
  replicas: 2
  selector:
    matchLabels:
      app: cache
  template:
    metadata:
      labels:
        app: cache
    spec:
      containers:
      - name: redis
        image: redis:7
        volumeMounts:
        - name: data
          mountPath: /data
  volumeClaimTemplates:
  - metadata:
      name: data
    spec:
      accessModes: ["ReadWriteOnce"]
      storageClassName: local-path
      resources:
        requests:
          storage: 100Mi
```

```bash
k apply -f cache.yaml
k -n work-selfheal-04 rollout status statefulset/cache
k -n work-selfheal-04 get pods,pvc
```

Why it works: a StatefulSet creates its Pods one after the other with fixed names, `cache-0` then `cache-1`. For every Pod it creates a claim from the template, named `<template>-<pod>`, so `data-cache-0` and `data-cache-1`. A Pod that is replaced gets the same name and the same claim back, which is what keeps its data. The headless Service named in `serviceName` gives each Pod a DNS name of its own, `cache-0.cache.work-selfheal-04.svc.cluster.local`. The claims of `local-path` stay `Pending` until their Pod is scheduled, because that class binds on first use.
