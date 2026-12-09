---
id: xa-04
title: Recover a stuck rollout and tune the update strategy
domain: workloads
competency: work-deploy
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
  - label: kubectl rollout
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_rollout/
---

## Task

Somebody changed Deployment `portal` in namespace `xa-04` and the rollout never finished.

1. Roll the Deployment back to its previous, working revision.
2. Change its update strategy so that during a rolling update no Pod may be unavailable (`maxUnavailable` 0) and at most 2 extra Pods may be created (`maxSurge` 2).
3. Then update the Deployment to image `nginx:1.28` and wait until the rollout is complete.

When you finish, the Deployment must have 4 ready replicas that all run `nginx:1.28`.

## Hints

### Hint

`kubectl -n xa-04 rollout status deployment/portal` and `kubectl -n xa-04 get pods` show what is stuck. `kubectl -n xa-04 rollout history deployment/portal` lists the revisions.

### Hint

`kubectl rollout undo deployment/<name>` returns to the previous revision. It does not touch the strategy, which is not part of the Pod template.

### Hint

The strategy lives in `spec.strategy.rollingUpdate`. Set it with `kubectl edit` or with `kubectl patch deployment portal -p '{"spec":{"strategy":{"rollingUpdate":{...}}}}'`. Then `kubectl set image`.

## Checks

- Deployment portal runs nginx:1.28 with 4 ready and up-to-date replicas
- Update strategy is RollingUpdate with maxUnavailable 0 and maxSurge 2
- The Deployment went through a rollback and a new rollout (revision 4 or higher)

## Solution

```bash
k -n xa-04 get pods                          # two Pods in ErrImagePull / ImagePullBackOff
k -n xa-04 rollout history deployment/portal

k -n xa-04 rollout undo deployment/portal
k -n xa-04 rollout status deployment/portal

k -n xa-04 patch deployment portal \
  -p '{"spec":{"strategy":{"type":"RollingUpdate","rollingUpdate":{"maxUnavailable":0,"maxSurge":2}}}}'

k -n xa-04 set image deployment/portal nginx=nginx:1.28
k -n xa-04 rollout status deployment/portal
k -n xa-04 get deploy portal -o wide
```

Why it works: the broken change asked for an image tag that does not exist, so the new ReplicaSet could never get a Pod ready and the rollout stopped half way with the old Pods still serving. `rollout undo` makes the previous ReplicaSet the current one again, which counts as a new revision. `maxUnavailable: 0` tells the Deployment controller to never remove an old Pod before a new one is ready, and `maxSurge: 2` lets it create two new Pods at a time on top of the desired 4. Changing the strategy does not create a revision, because only changes to the Pod template do.
