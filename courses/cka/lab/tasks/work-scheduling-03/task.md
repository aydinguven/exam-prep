---
id: work-scheduling-03
title: A Deployment that creates no Pods
domain: workloads
competency: work-scheduling
host: cp1
minutes: 8
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Resource quotas
    url: https://kubernetes.io/docs/concepts/policy/resource-quotas/
  - label: Resource management for Pods and containers
    url: https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/
---

## Task

In namespace `work-scheduling-03` the Deployment `web` (image `nginx:1.27`) should run 3 replicas. It shows `0/3` and `kubectl get pods` lists nothing at all.

Find out why no Pods are created and fix it so that 3 replicas are ready.

The namespace's ResourceQuota `team-quota` is company policy: do not change or delete it.

## Hints

### Hint

No Pods means the problem is not in a Pod. Walk down the chain: Deployment, then ReplicaSet. `kubectl -n work-scheduling-03 describe rs` shows the error in its Events, and `kubectl -n work-scheduling-03 get events` shows it too.

### Hint

The message is `failed quota: team-quota: must specify limits.cpu ...`. A quota on CPU and memory requests or limits makes those fields mandatory for every new Pod in the namespace. `kubectl -n work-scheduling-03 describe quota team-quota` shows what is limited and how much is used.

### Hint

Give the container requests and limits for both CPU and memory, small enough that 3 Pods (plus one extra during a rollout) fit inside the quota. `kubectl set resources deployment web --requests=... --limits=...` does it without an editor.

## Checks

- Deployment web has 3 ready replicas of image nginx:1.27
- ResourceQuota team-quota is unchanged and counts the Pods of web

## Solution

```bash
k -n work-scheduling-03 get deploy,rs,pods
k -n work-scheduling-03 describe rs | tail -5
# Error creating: pods "web-..." is forbidden: failed quota: team-quota:
# must specify limits.cpu for: nginx; limits.memory for: nginx; requests.cpu for: nginx; requests.memory for: nginx
k -n work-scheduling-03 describe quota team-quota

k -n work-scheduling-03 set resources deployment web \
  --requests=cpu=100m,memory=64Mi --limits=cpu=200m,memory=128Mi
k -n work-scheduling-03 rollout status deployment/web
k -n work-scheduling-03 describe quota team-quota
```

Why it works: a ResourceQuota is enforced when a Pod is created. If it limits `requests.cpu`, `limits.memory` and so on, the API server must be able to add the new Pod's values to the namespace total, so it rejects any Pod that does not state them. The Deployment and ReplicaSet are created normally; it is the ReplicaSet's attempt to create Pods that is refused, which is why the error is only visible on the ReplicaSet and in the events. With requests of 100m/64Mi and limits of 200m/128Mi, three Pods use 300m/192Mi and 600m/384Mi, well inside the quota of 1 CPU/1Gi requests and 2 CPU/2Gi limits. A LimitRange with default requests and limits in the namespace would also fix it, because it fills in the missing values before the quota is checked.
