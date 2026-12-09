---
id: ma-15
title: A namespace budget and a Deployment that fits it
domain: environment
competency: env-quotas
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Resource Quotas
    url: https://kubernetes.io/docs/concepts/policy/resource-quotas/
  - label: Resource Management for Pods and Containers
    url: https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/
---

## Task

In namespace `ma-15`, Deployment `billing` runs 3 replicas with one container named `billing`. The container has no resource requests or limits.

1. Create a ResourceQuota named `billing-quota` in namespace `ma-15` with these hard limits:
   - `pods`: `6`
   - `requests.cpu`: `1`
   - `requests.memory`: `1Gi`
   - `limits.cpu`: `2`
   - `limits.memory`: `2Gi`
2. Change container `billing` of Deployment `billing` so that it requests cpu `200m` and memory `128Mi`, and is limited to cpu `400m` and memory `256Mi`.

Write the quantities exactly in the form given. When you finish, all 3 replicas run with the new resources and are counted by the quota. The Deployment keeps 3 replicas. Leave no other Pods in the namespace.

## Hints

### Hint

`kubectl create quota -h` shows how to set several hard limits in one `--hard` list. `kubectl set resources -h` changes requests and limits of a Deployment's container without opening an editor.

### Hint

Once a quota limits `requests.cpu` or `limits.memory`, every new Pod in the namespace must declare that value, or the API server rejects it. Pods that were running before the quota stay, but the Pods of the next rollout need all four values.

### Hint

`kubectl -n ma-15 create quota billing-quota --hard=pods=6,requests.cpu=1,requests.memory=1Gi,limits.cpu=2,limits.memory=2Gi` and `kubectl -n ma-15 set resources deployment billing -c billing --requests=cpu=200m,memory=128Mi --limits=cpu=400m,memory=256Mi`. Then `kubectl -n ma-15 describe quota billing-quota` shows what is used.

## Checks

- ResourceQuota billing-quota has the hard limits pods 6, requests.cpu 1, requests.memory 1Gi, limits.cpu 2 and limits.memory 2Gi
- Container billing of Deployment billing requests cpu 200m and memory 128Mi
- Container billing of Deployment billing is limited to cpu 400m and memory 256Mi
- All 3 replicas of Deployment billing are updated and ready, and every Pod requests cpu 200m
- ResourceQuota billing-quota counts 3 Pods, 600m of CPU requests and 768Mi of memory limits

## Solution

```bash
k -n ma-15 create quota billing-quota \
  --hard=pods=6,requests.cpu=1,requests.memory=1Gi,limits.cpu=2,limits.memory=2Gi

k -n ma-15 set resources deployment billing -c billing \
  --requests=cpu=200m,memory=128Mi --limits=cpu=400m,memory=256Mi

k -n ma-15 rollout status deployment/billing
k -n ma-15 describe quota billing-quota
```

The quota as YAML:

```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: billing-quota
  namespace: ma-15
spec:
  hard:
    pods: "6"
    requests.cpu: "1"
    requests.memory: 1Gi
    limits.cpu: "2"
    limits.memory: 2Gi
```

And the part of the Deployment that `kubectl set resources` writes:

```yaml
      containers:
      - name: billing
        resources:
          requests:
            cpu: 200m
            memory: 128Mi
          limits:
            cpu: 400m
            memory: 256Mi
```

Why it works: a ResourceQuota caps the sum over all Pods in its namespace. As soon as it names `requests.cpu`, `requests.memory`, `limits.cpu` or `limits.memory`, the API server rejects any new Pod that leaves that value out, because it could not be counted. Changing `resources` in the Pod template starts a rolling update, and the new Pods carry all four values, so they are admitted. Three Pods use 600m of the 1 CPU of requests and 768Mi of the 2Gi of memory limits, which leaves room for the extra Pod a rolling update starts for a moment. Without the new resources, the next Pod the Deployment creates would fail with "must specify limits.cpu" and show up only as an event on the ReplicaSet.
