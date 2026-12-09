---
id: env-quotas-01
title: Give a namespace a budget and default resources
domain: environment
competency: env-quotas
host: cp1
minutes: 9
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Resource quotas
    url: https://kubernetes.io/docs/concepts/policy/resource-quotas/
  - label: Limit ranges
    url: https://kubernetes.io/docs/concepts/policy/limit-range/
  - label: Configure default memory requests and limits for a namespace
    url: https://kubernetes.io/docs/tasks/administer-cluster/manage-resources/memory-default-namespace/
---

## Task

Namespace `env-quotas-01` is empty. Prepare it for a team, in this order:

1. Create a ResourceQuota named `team-budget` with these hard limits: `pods` `5`, `requests.cpu` `1`, `requests.memory` `1Gi`, `limits.cpu` `2`, `limits.memory` `2Gi`.
2. Create a LimitRange named `container-defaults` with one entry of type `Container`. A container that sets nothing must get the requests `cpu: 100m` and `memory: 64Mi` and the limits `cpu: 200m` and `memory: 128Mi`.
3. Create a Pod named `probe` with the image `nginx:1.27` and **no** `resources` section of its own. It must be admitted and Running, with the defaults from step 2.

Write the values exactly in the form shown (`1`, `1Gi`, `100m`, `64Mi`).

## Hints

### Hint

`kubectl create quota --help` shows the `--hard` flag, which takes all the limits as one comma-separated list of `key=value` pairs. `quota` is the short name of `resourcequota`.

### Hint

There is no `kubectl create` command for a LimitRange. Copy the example from the "Limit ranges" docs page and edit it. The default request is under `defaultRequest`, the default limit under `default`, both in an entry with `type: Container`.

### Hint

A quota that names `requests.cpu` or `limits.memory` rejects every Pod that does not set them. The LimitRange fills them in at admission, so it must exist before you create the Pod. `kubectl run probe --image=nginx:1.27` is enough; then compare `kubectl get pod probe -o yaml` with `kubectl describe quota team-budget`.

## Checks

- ResourceQuota team-budget has the hard limits pods 5, requests.cpu 1, requests.memory 1Gi, limits.cpu 2 and limits.memory 2Gi
- LimitRange container-defaults gives containers a default request of cpu 100m and memory 64Mi
- LimitRange container-defaults gives containers a default limit of cpu 200m and memory 128Mi
- Pod probe runs image nginx:1.27 and is Running
- The container of Pod probe got requests cpu 100m, memory 64Mi and limits cpu 200m, memory 128Mi
- ResourceQuota team-budget counts 1 Pod with 100m of CPU requests

## Solution

```bash
k -n env-quotas-01 create quota team-budget \
  --hard=pods=5,requests.cpu=1,requests.memory=1Gi,limits.cpu=2,limits.memory=2Gi
```

Save the LimitRange as `limits.yaml`:

```yaml
apiVersion: v1
kind: LimitRange
metadata:
  name: container-defaults
  namespace: env-quotas-01
spec:
  limits:
  - type: Container
    defaultRequest:
      cpu: 100m
      memory: 64Mi
    default:
      cpu: 200m
      memory: 128Mi
```

```bash
k apply -f limits.yaml
k -n env-quotas-01 describe limitrange container-defaults

k -n env-quotas-01 run probe --image=nginx:1.27
k -n env-quotas-01 get pod probe -o jsonpath='{.spec.containers[0].resources}{"\n"}'
k -n env-quotas-01 describe quota team-budget       # pods 1/5, requests.cpu 100m/1, ...
```

Why it works: the ResourceQuota is a budget for the whole namespace, and because it names `requests.*` and `limits.*`, every new Pod must carry those values or it is rejected with `must specify ...`. The LimitRange runs first at admission and writes `defaultRequest` and `default` into any container that sets nothing, so the bare `kubectl run` Pod arrives at the quota with requests of 100m and 64Mi and limits of 200m and 128Mi, fits, and is charged against the budget. Had the Pod been created before the LimitRange, it would have been refused; a Pod that already ran would have kept its empty resources, because both objects only act when a Pod is created.
