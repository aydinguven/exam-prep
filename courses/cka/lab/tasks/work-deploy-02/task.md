---
id: work-deploy-02
title: Zero-downtime strategy on a paused Deployment
domain: workloads
competency: work-deploy
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
---

## Task

In namespace `work-deploy-02` there is a Deployment named `api` with 4 replicas of `nginx:1.27`. Its rollouts are currently paused, and its update strategy stops every Pod before starting new ones.

1. Change the update strategy so that during an update the number of ready Pods never drops below 4 and at most 1 extra Pod is created at a time.
2. Update the container image to `nginx:1.28`.
3. Make sure the rollout actually runs and finishes.

When you finish, all 4 replicas must run `nginx:1.28`.

## Hints

### Hint

`kubectl -n work-deploy-02 get deploy api -o yaml | grep -A5 strategy` shows the current strategy. The two types are `Recreate` and `RollingUpdate`. Only `RollingUpdate` has the settings `maxSurge` and `maxUnavailable`.

### Hint

"Never below 4 ready" means `maxUnavailable: 0`. "At most 1 extra" means `maxSurge: 1`. Use `kubectl edit` or `kubectl patch` to change `spec.strategy`.

### Hint

A paused Deployment records your changes but starts no rollout. `kubectl rollout resume deployment/api` lets it go, and `kubectl rollout status deployment/api` waits for the end.

## Checks

- Deployment api uses the RollingUpdate strategy
- maxSurge is 1
- maxUnavailable is 0
- Deployment api is not paused
- Pod template uses image nginx:1.28
- All 4 replicas are updated and ready

## Solution

```bash
k -n work-deploy-02 patch deployment api -p '{"spec":{"strategy":{"type":"RollingUpdate","rollingUpdate":{"maxSurge":1,"maxUnavailable":0}}}}'
k -n work-deploy-02 set image deployment/api nginx=nginx:1.28

k -n work-deploy-02 rollout resume deployment/api
k -n work-deploy-02 rollout status deployment/api
k -n work-deploy-02 get deploy api -o wide
```

With `kubectl edit deployment api` the result must look like this:

```yaml
spec:
  strategy:
    type: RollingUpdate
    rollingUpdate:
      maxSurge: 1
      maxUnavailable: 0
```

Why it works: `Recreate` deletes all old Pods first, which means downtime. `RollingUpdate` replaces Pods step by step: `maxSurge` is how many Pods above the wanted count may exist, `maxUnavailable` is how many below it may be missing. With 1 and 0 the Deployment starts one new Pod, waits until it is ready, removes one old Pod, and repeats. While a Deployment is paused (`spec.paused: true`) changes to the Pod template are stored but no new ReplicaSet is rolled out, so the image change only takes effect after `rollout resume`.
