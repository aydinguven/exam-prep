---
id: dep-rolling-02
title: A rollout that never finishes
domain: deployment
competency: dep-rolling
host: cp1
minutes: 6
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Rolling back a Deployment
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-back-a-deployment
  - label: Failed Deployment
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#failed-deployment
  - label: kubectl rollout
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_rollout/
---

## Task

In namespace `dep-rolling-02`, Deployment `catalog` (4 replicas) was updated a few minutes ago. The update never finished: `kubectl rollout status deployment/catalog` keeps waiting, and the application runs with fewer ready Pods than it should have.

Find out what is wrong with the new revision, then return the Deployment to its last working revision.

- Do not delete the Deployment, and do not create a new one.
- When you finish, all 4 replicas must be ready, they must all run the image of the working revision, and no failing Pod may be left in the namespace.

## Hints

### Hint

`kubectl -n dep-rolling-02 get deploy,rs,pods` shows the whole chain. There are two ReplicaSets: the old one still has running Pods, the new one has Pods that are not ready. Look at the STATUS column of the new Pods, and run `kubectl describe pod` on one of them to read its events.

### Hint

`kubectl rollout history deployment/catalog` lists the revisions with their change-cause. `kubectl rollout history deployment/catalog --revision=1` prints the Pod template of one revision, so you can compare the images.

### Hint

`kubectl rollout undo deployment/catalog` puts the Pod template of the previous revision back. Follow it with `kubectl rollout status deployment/catalog`.

## Checks

- Container web of Deployment catalog uses image nginx:1.27 again
- All 4 replicas are updated and ready, with no extra Pods
- No container in the namespace is waiting, so nothing is left in ErrImagePull or ImagePullBackOff
- The Deployment was rolled back, not recreated: its revision is higher than 2

## Solution

```bash
k -n dep-rolling-02 get deploy,rs,pods                    # READY 3/4, two Pods in ImagePullBackOff
k -n dep-rolling-02 describe pod -l app=catalog | grep -A8 Events
k -n dep-rolling-02 rollout history deployment/catalog
k -n dep-rolling-02 rollout history deployment/catalog --revision=2   # image nginx:1.28.404

k -n dep-rolling-02 rollout undo deployment/catalog
k -n dep-rolling-02 rollout status deployment/catalog
k -n dep-rolling-02 get deploy,rs,pods                    # 4/4, the new ReplicaSet is at 0
k -n dep-rolling-02 rollout history deployment/catalog    # revisions 2 and 3
```

Why it works: the second revision asks for the tag `nginx:1.28.404`, which does not exist, so its Pods can never start. A rolling update only removes old Pods as new ones become ready, which is why three old Pods kept serving and the rollout simply stopped. `kubectl rollout undo` copies the Pod template of the previous revision back into the Deployment. That template still has a ReplicaSet (kept at a lower scale, not deleted), so the Deployment scales it back to 4 and scales the broken one to 0, which deletes the failing Pods. The old revision 1 becomes revision 3: an undo moves the revision number forward, it does not go back in time. Setting the image back by hand with `kubectl set image deployment/catalog web=nginx:1.27` ends in the same state, because the template is again identical to that of the old ReplicaSet.
