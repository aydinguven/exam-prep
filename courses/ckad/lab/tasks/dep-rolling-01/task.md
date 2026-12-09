---
id: dep-rolling-01
title: Update an image without losing capacity
domain: deployment
competency: dep-rolling
host: cp1
minutes: 7
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
  - label: Rolling update strategy
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-update-deployment
---

## Task

In namespace `dep-rolling-01` there is a Deployment named `web` running 4 replicas of `nginx:1.27`.

1. Change its update strategy so that a rolling update never takes a running Pod away before its replacement is ready (`maxUnavailable` of `0`), and may start up to `2` extra Pods at a time (`maxSurge`).
2. Update the container image to `nginx:1.28`.
3. Record the reason for the change by setting the annotation `kubernetes.io/change-cause` on the Deployment to `nginx 1.28`.

When you finish, all 4 replicas must run the new image and be ready.

## Hints

### Hint

The strategy lives under `spec.strategy.rollingUpdate`. `kubectl explain deployment.spec.strategy.rollingUpdate` shows the two fields. `kubectl edit deployment web` is the quickest way to set them.

### Hint

`kubectl set image deployment/<name> <container>=<image>` changes the image without opening an editor. Find the container name with `kubectl get deploy web -o wide`.

### Hint

`kubectl annotate deployment web kubernetes.io/change-cause="nginx 1.28"` sets the text that `kubectl rollout history` shows. `kubectl rollout status deployment/web` waits until the rollout has finished.

## Checks

- Deployment web uses the RollingUpdate strategy with maxUnavailable 0
- Deployment web has maxSurge 2
- Deployment web runs image nginx:1.28
- All 4 replicas are updated and ready
- The Deployment carries the change-cause "nginx 1.28"

## Solution

```bash
k -n dep-rolling-01 patch deployment web -p '{"spec":{"strategy":{"type":"RollingUpdate","rollingUpdate":{"maxUnavailable":0,"maxSurge":2}}}}'
k -n dep-rolling-01 set image deployment/web nginx=nginx:1.28
k -n dep-rolling-01 annotate deployment web kubernetes.io/change-cause="nginx 1.28"
k -n dep-rolling-01 rollout status deployment/web
k -n dep-rolling-01 rollout history deployment/web
```

Why it works: a Deployment replaces Pods through a new ReplicaSet. `maxUnavailable: 0` forbids it to scale the old ReplicaSet down until new Pods are ready, so capacity never drops below 4, and `maxSurge: 2` lets it run up to 6 Pods for a moment to make progress. Changing the strategy alone starts no rollout, because only a change to the Pod template (here the image) creates a new revision. The change-cause annotation is copied to that revision and shows up in `rollout history`.
