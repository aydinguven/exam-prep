---
id: work-deploy-01
title: Roll out a new image, then roll it back
domain: workloads
competency: work-deploy
host: cp1
minutes: 7
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
---

## Task

In namespace `work-deploy-01` there is a Deployment named `shop` running `nginx:1.27`.

1. Update it to image `nginx:1.28` and record the reason for the change as `upgrade to 1.28` in the `kubernetes.io/change-cause` annotation.
2. The new version turns out to be unwanted. Roll the Deployment back to the previous revision.
3. Scale it to `4` replicas.

When you finish, the Deployment must run `nginx:1.27` with 4 ready replicas.

## Hints

### Hint

`kubectl set image deployment/<name> <container>=<image>` changes the image without opening an editor. Find the container name with `kubectl get deploy shop -o yaml` or `kubectl describe`.

### Hint

`kubectl annotate deployment shop kubernetes.io/change-cause="..."` sets the text shown in `kubectl rollout history`.

### Hint

`kubectl rollout undo deployment/shop` goes back one revision. `kubectl rollout status` waits until the rollout finishes.

## Checks

- Deployment shop runs image nginx:1.27
- Deployment shop has 4 ready replicas
- Rollout history has at least 3 revisions
- A revision carries the change-cause "upgrade to 1.28"

## Solution

```bash
k -n work-deploy-01 set image deployment/shop nginx=nginx:1.28
k -n work-deploy-01 annotate deployment shop kubernetes.io/change-cause="upgrade to 1.28"
k -n work-deploy-01 rollout status deployment/shop

k -n work-deploy-01 rollout history deployment/shop
k -n work-deploy-01 rollout undo deployment/shop
k -n work-deploy-01 rollout status deployment/shop

k -n work-deploy-01 scale deployment shop --replicas=4
k -n work-deploy-01 get deploy shop -o wide
```

Why it works: every change to the Pod template creates a new ReplicaSet and a new revision. `rollout undo` re-activates the previous ReplicaSet, which itself becomes a new revision (so the history shows 2 and 3, not 1 and 2). Scaling does not touch the Pod template, so it creates no revision.
