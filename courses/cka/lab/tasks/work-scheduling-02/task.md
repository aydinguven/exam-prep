---
id: work-scheduling-02
title: Reserve a node with a taint and let one Pod in
domain: workloads
competency: work-scheduling
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Taints and tolerations
    url: https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/
  - label: Assigning Pods to nodes
    url: https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/
---

## Task

Node `w1` is to be reserved for batch work.

1. Taint node `w1` with key `dedicated`, value `batch` and effect `NoSchedule`.
2. In namespace `work-scheduling-02` create a Pod named `batch-worker` with image `busybox:1.36` and the command `sleep 3600`.
3. The Pod must have a toleration for the taint with key `dedicated`, and it must run on `w1`.

## Hints

### Hint

`kubectl taint node <node> key=value:Effect` adds a taint. Check with `kubectl describe node w1 | grep -i taint`.

### Hint

A toleration only allows a Pod onto a tainted node. It does not send it there: the scheduler may still pick `w2`. You need a second rule that attracts the Pod to `w1`. Every node has the label `kubernetes.io/hostname`.

### Hint

Generate the Pod with `kubectl run batch-worker --image=busybox:1.36 --dry-run=client -o yaml -- sleep 3600`, then add `tolerations` and a `nodeSelector` with `kubernetes.io/hostname: w1` under `spec`.

## Checks

- Node w1 has the taint dedicated=batch:NoSchedule
- Pod batch-worker has a toleration for the key dedicated
- Pod batch-worker is Running on node w1

## Solution

```bash
k taint node w1 dedicated=batch:NoSchedule
k -n work-scheduling-02 run batch-worker --image=busybox:1.36 --dry-run=client -o yaml -- sleep 3600 > pod.yaml
vim pod.yaml
```

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: batch-worker
  namespace: work-scheduling-02
spec:
  nodeSelector:
    kubernetes.io/hostname: w1
  tolerations:
  - key: dedicated
    operator: Equal
    value: batch
    effect: NoSchedule
  containers:
  - name: batch-worker
    image: busybox:1.36
    args: ["sleep", "3600"]
```

```bash
k apply -f pod.yaml
k -n work-scheduling-02 get pod batch-worker -o wide
```

Why it works: a taint repels Pods from a node; `NoSchedule` means the scheduler will not place new Pods there unless they tolerate the taint (Pods already running stay). The toleration must match the taint's key, value and effect (`operator: Equal`), or only key and effect with `operator: Exists`. Taints push away and tolerations only lift that ban, so the `nodeSelector` is what actually pulls the Pod to `w1`. Without it the Pod could just as well start on `w2`.
