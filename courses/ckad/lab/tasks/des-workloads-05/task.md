---
id: des-workloads-05
title: Stable names and a volume for every replica
domain: design
competency: des-workloads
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

A message queue must run as two replicas. Each replica needs a name that never changes and storage of its own that it gets back after a restart. Choose the workload resource that provides this.

In namespace `des-workloads-05` create:

1. A headless Service named `queue` that selects Pods labelled `app=queue` and has port `6379`.
2. A workload named `queue` with `2` replicas and image `redis:7`. Its Pods are labelled `app=queue`, are named `queue-0` and `queue-1`, and are governed by the Service `queue`.
3. Each Pod gets its own PersistentVolumeClaim from a claim template named `data`: StorageClass `local-path`, access mode `ReadWriteOnce`, `100Mi`, mounted at `/data`.

## Hints

### Hint

Fixed Pod names with a number at the end and one claim per Pod are what a StatefulSet gives. A Deployment gives random names and one shared claim.

### Hint

There is no `kubectl create statefulset`. Generate a Deployment with `--dry-run=client -o yaml`, change `kind` to `StatefulSet`, remove `strategy`, and add `serviceName: queue` under `spec`. The headless Service is a Service with `clusterIP: None`.

### Hint

`volumeClaimTemplates` is a list under `spec` of the StatefulSet, next to `template`. Each entry has `metadata.name` and a `spec` like that of a PersistentVolumeClaim. The container mounts it by that name under `volumeMounts`.

## Checks

- Service queue is headless and selects app=queue
- StatefulSet queue has serviceName queue, 2 replicas and image redis:7
- The claim template data asks StorageClass local-path for 100Mi
- The container mounts the volume data at /data
- Pods queue-0 and queue-1 are ready
- PersistentVolumeClaims data-queue-0 and data-queue-1 are Bound

## Solution

```yaml
apiVersion: v1
kind: Service
metadata:
  name: queue
  namespace: des-workloads-05
spec:
  clusterIP: None
  selector:
    app: queue
  ports:
  - port: 6379
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: queue
  namespace: des-workloads-05
spec:
  serviceName: queue
  replicas: 2
  selector:
    matchLabels:
      app: queue
  template:
    metadata:
      labels:
        app: queue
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
k apply -f queue.yaml
k -n des-workloads-05 rollout status statefulset/queue
k -n des-workloads-05 get pods,pvc
```

Why it works: a StatefulSet creates its Pods one after the other with fixed names, `queue-0` then `queue-1`. For every Pod it creates a claim from the template, named `<template>-<pod>`, so `data-queue-0` and `data-queue-1`. A Pod that is replaced gets the same name and the same claim back, which keeps its data. The headless Service named in `serviceName` gives each Pod its own DNS name, `queue-0.queue.des-workloads-05.svc.cluster.local`. The claims of `local-path` stay `Pending` until their Pod is scheduled, because that class binds on first use.
