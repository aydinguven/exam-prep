---
id: dep-strategies-03
title: Two versions must never run together
domain: deployment
competency: dep-strategies
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Deployment strategy
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#strategy
  - label: Recreate Deployment
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#recreate-deployment
  - label: Update strategies compared
    url: https://kubernetes.io/docs/concepts/workloads/management/#update-strategies
---

## Task

In namespace `dep-strategies-03`, Deployment `ledger` runs 3 replicas of `nginx:1.27`. The next release changes the format of the data the application writes, so Pods of the old version and Pods of the new version must never run at the same time. A short outage during the update is accepted.

1. Change the update strategy of `ledger` so that an update first stops all old Pods and only then starts the new ones.
2. Then release the new version: image `nginx:1.28`, and the environment variable `SCHEMA_VERSION` of container `app` set to `2`.

When you finish, all 3 replicas must run the new version and be ready. Do not delete the Deployment.

## Hints

### Hint

A Deployment has two strategy types. `kubectl explain deployment.spec.strategy` names them. The current one is shown by `kubectl -n dep-strategies-03 get deploy ledger -o yaml` under `spec.strategy`.

### Hint

If the API server refuses the change with `spec.strategy.rollingUpdate: Forbidden` (it may not be specified when the strategy type is `Recreate`), the old `rollingUpdate` block is still there. Remove it in the same change. In `kubectl edit`, delete the three lines; in a patch, set `"rollingUpdate":null`.

### Hint

Change the strategy first. It starts no rollout, because the Pod template did not change. Then change the image and the variable, for example with `kubectl set image deployment/ledger app=nginx:1.28` and `kubectl set env deployment/ledger SCHEMA_VERSION=2`, and wait with `kubectl rollout status deployment/ledger`.

## Checks

- Deployment ledger uses the Recreate strategy
- Container app of Deployment ledger uses image nginx:1.28
- Exactly 3 Pods of ledger exist, all run nginx:1.28, and the Deployment reports 3 updated and ready replicas
- A running Pod of ledger has SCHEMA_VERSION=2 in container app

## Solution

```bash
k -n dep-strategies-03 get deploy ledger -o jsonpath='{.spec.strategy}{"\n"}'

k -n dep-strategies-03 patch deployment ledger \
  -p '{"spec":{"strategy":{"type":"Recreate","rollingUpdate":null}}}'

# Both template changes in one request: one rollout, one outage.
k -n dep-strategies-03 patch deployment ledger \
  -p '{"spec":{"template":{"spec":{"containers":[{"name":"app","image":"nginx:1.28","env":[{"name":"SCHEMA_VERSION","value":"2"}]}]}}}}'

k -n dep-strategies-03 rollout status deployment/ledger
k -n dep-strategies-03 get pods
k -n dep-strategies-03 exec deploy/ledger -- printenv SCHEMA_VERSION
```

`kubectl edit deployment ledger` reaches the same result: replace the `strategy` block by `type: Recreate` alone, save, then edit again for the image and the value. `kubectl set image` followed by `kubectl set env` also works, at the price of two rollouts and so two outages.

Why it works: with `RollingUpdate` the Deployment starts new Pods while old ones still run, which is exactly what this application cannot take. With `Recreate` it scales the old ReplicaSet to 0, waits until those Pods are gone, and only then scales the new ReplicaSet up, so the two versions never overlap and the application is down in between. `Recreate` has no settings of its own, and the API server rejects a `rollingUpdate` block next to it, which is why the block must be removed in the same change. The strategy is not part of the Pod template, so changing it creates no revision; the image and the variable are, so they start the rollout.
