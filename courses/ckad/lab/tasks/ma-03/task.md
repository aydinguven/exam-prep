---
id: ma-03
title: Tune a rollout, update, then roll back
domain: deployment
competency: dep-rolling
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
  - label: Rolling back a Deployment
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-back-a-deployment
---

## Task

In namespace `ma-03`, Deployment `checkout` runs 4 replicas of `nginx:1.27` in a container named `web`.

1. Set the rolling update parameters of the Deployment to `maxSurge` `2` and `maxUnavailable` `1`. Use these plain numbers, not percentages.
2. Update the image of container `web` to `nginx:1.28` and wait until the rollout has finished.
3. The new version is reported as faulty. Roll the Deployment back to the previous revision.

End state: the Deployment runs `nginx:1.27` again with all 4 replicas ready, the values from step 1 are still set, and the Deployment is at revision `3`.

## Hints

### Hint

The two parameters are under `spec.strategy.rollingUpdate`. Change them with `kubectl edit` or `kubectl patch`. This alone does not start a rollout.

### Hint

`kubectl set image deployment/<name> <container>=<image>` starts the update, `kubectl rollout status deployment/<name>` waits for it, `kubectl rollout history deployment/<name>` lists the revisions.

### Hint

`kubectl -n ma-03 rollout undo deployment/checkout` returns to the previous revision. It restores the Pod template only, so the strategy values stay. The old revision 1 comes back as revision 3.

## Checks

- Deployment checkout uses RollingUpdate with maxSurge 2 and maxUnavailable 1
- Image nginx:1.28 was rolled out and its ReplicaSet is scaled to 0 again
- Deployment checkout is at revision 3 or higher
- After the rollback all 4 replicas run nginx:1.27 and are ready

## Solution

```bash
k -n ma-03 patch deployment checkout -p '{"spec":{"strategy":{"rollingUpdate":{"maxSurge":2,"maxUnavailable":1}}}}'
k -n ma-03 set image deployment/checkout web=nginx:1.28
k -n ma-03 rollout status deployment/checkout
k -n ma-03 rollout history deployment/checkout

k -n ma-03 rollout undo deployment/checkout
k -n ma-03 rollout status deployment/checkout
k -n ma-03 get deployment checkout -o wide
k -n ma-03 get rs
```

Why it works: every change to the Pod template creates a new ReplicaSet and a new revision; the old ReplicaSet is kept with 0 replicas. `rollout undo` scales the previous ReplicaSet up again and the current one down, and numbers the result as a new revision, here 3. The update strategy is not part of the Pod template, so changing it creates no revision and an undo does not touch it. `maxSurge: 2` allows up to 6 Pods during a rollout and `maxUnavailable: 1` requires at least 3 of them to be available.
