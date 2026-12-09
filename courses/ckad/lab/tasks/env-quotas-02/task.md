---
id: env-quotas-02
title: A Deployment that the quota keeps at zero
domain: environment
competency: env-quotas
host: cp1
minutes: 9
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Resource quotas
    url: https://kubernetes.io/docs/concepts/policy/resource-quotas/
  - label: Configure memory and CPU quotas for a namespace
    url: https://kubernetes.io/docs/tasks/administer-cluster/manage-resources/quota-memory-cpu-namespace/
  - label: Resource management for Pods and containers
    url: https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/
---

## Task

In namespace `env-quotas-02`, Deployment `catalog` should run 4 replicas of `nginx:1.27`, but `kubectl get deploy` shows none of them ready and there are no Pods at all. The namespace has a ResourceQuota named `compute-budget`.

Find out why and fix it so that all **4** replicas run and are ready.

- Do not change or delete the ResourceQuota, and do not change the number of replicas.
- Keep the image `nginx:1.27`. Any CPU and memory values are fine as long as all 4 Pods fit into the quota together.
- When you are done, leave no other Pods running in the namespace.

## Hints

### Hint

The Deployment exists, so the problem is with its Pods. The ReplicaSet creates them, and its events say why it cannot: `kubectl -n env-quotas-02 describe rs`, look for `FailedCreate`.

### Hint

A quota that names `requests.cpu`, `requests.memory` or `limits.memory` refuses every Pod that does not set that value for each container. `kubectl -n env-quotas-02 describe quota compute-budget` lists the keys and the budget.

### Hint

Divide each hard limit by 4: one Pod may request at most `125m` of CPU and `64Mi` of memory and have a memory limit of at most `128Mi`. `kubectl set resources` sets all three in one command and starts a new rollout.

## Checks

- Deployment catalog still wants 4 replicas, and all 4 are updated and ready
- ResourceQuota compute-budget still has the hard limits requests.cpu 500m, requests.memory 256Mi, limits.memory 512Mi and pods 6, and counts 4 Pods with CPU requests

## Solution

```bash
k -n env-quotas-02 get deploy catalog               # READY 0/4
k -n env-quotas-02 describe rs | grep -A3 Events     # FailedCreate ... failed quota: compute-budget: must specify limits.memory ...
k -n env-quotas-02 describe quota compute-budget     # requests.cpu 500m, requests.memory 256Mi, limits.memory 512Mi, pods 6

k -n env-quotas-02 set resources deployment catalog \
  --requests=cpu=100m,memory=64Mi --limits=memory=128Mi
k -n env-quotas-02 rollout status deployment/catalog
k -n env-quotas-02 describe quota compute-budget     # requests.cpu 400m/500m, pods 4/6
```

Why it works: a ResourceQuota checks Pods, not Deployments, so the Deployment was accepted and its ReplicaSet was then refused each time it tried to create a Pod, because the Pod template set no requests or limits while the quota names `requests.cpu`, `requests.memory` and `limits.memory`. Setting all three in the template starts a new ReplicaSet whose Pods carry the values. Four Pods at 100m and 64Mi with a 128Mi limit use 400m of 500m, 256Mi of 256Mi and 512Mi of 512Mi, so all of them are admitted. Values just above a quarter of the budget (for example `150m` of CPU) would let only three Pods in, and the fourth would stay refused with `exceeded quota`. A LimitRange with default requests and limits would also have worked; because it changes nothing in the Pod template, you would then start new Pods with `kubectl rollout restart deployment/catalog`.
