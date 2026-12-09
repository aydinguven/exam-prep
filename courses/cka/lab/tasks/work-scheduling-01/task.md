---
id: work-scheduling-01
title: Pin a Deployment to a labelled node
domain: workloads
competency: work-scheduling
host: cp1
minutes: 7
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Assigning Pods to nodes
    url: https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/
---

## Task

Node `w2` has fast disks.

1. Label node `w2`, and only `w2`, with `disktype=ssd`.
2. In namespace `work-scheduling-01` create a Deployment named `cache` with image `redis:7` and `2` replicas.
3. The scheduler must place the Pods of `cache` only on nodes that carry the label `disktype=ssd`.

## Hints

### Hint

`kubectl label node <node> key=value` adds a label. `kubectl get nodes -L disktype` shows the label as a column.

### Hint

Generate the Deployment with `kubectl create deployment cache --image=redis:7 --replicas=2 --dry-run=client -o yaml > cache.yaml`, then add a scheduling rule to the Pod template (`spec.template.spec`).

### Hint

The shortest rule is `nodeSelector` with `disktype: ssd`, at the same level as `containers:`. Required node affinity does the same with more typing.

## Checks

- Node w2 has the label disktype=ssd
- No other node has the label disktype=ssd
- Deployment cache uses image redis:7 and has 2 ready replicas
- Pod template selects nodes by the label disktype
- All Pods of the namespace run on w2

## Solution

```bash
k label node w2 disktype=ssd
k -n work-scheduling-01 create deployment cache --image=redis:7 --replicas=2 --dry-run=client -o yaml > cache.yaml
vim cache.yaml
```

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: cache
  namespace: work-scheduling-01
  labels:
    app: cache
spec:
  replicas: 2
  selector:
    matchLabels:
      app: cache
  template:
    metadata:
      labels:
        app: cache
    spec:
      nodeSelector:
        disktype: ssd
      containers:
      - name: redis
        image: redis:7
```

```bash
k apply -f cache.yaml
k -n work-scheduling-01 get pods -o wide
```

The same rule written as node affinity, in place of `nodeSelector`:

```yaml
      affinity:
        nodeAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
            nodeSelectorTerms:
            - matchExpressions:
              - key: disktype
                operator: In
                values: ["ssd"]
```

Why it works: the scheduler filters out every node whose labels do not match the Pod's `nodeSelector` (or its required node affinity). Only `w2` has `disktype=ssd`, so both replicas land there. If no node had the label, the Pods would stay `Pending` with the event `node(s) didn't match Pod's node affinity/selector`. "IgnoredDuringExecution" means that removing the label later does not evict Pods that already run.
