---
id: dep-rolling-04
title: Two changes, one rollout
domain: deployment
competency: dep-rolling
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Pausing and resuming a rollout
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#pausing-and-resuming-a-deployment
  - label: kubectl rollout
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_rollout/
  - label: kubectl set resources
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_set/kubectl_set_resources/
---

## Task

In namespace `dep-rolling-04`, Deployment `notifier` runs 3 replicas of `nginx:1.27`. Two changes to its container `app` are due:

- the image becomes `nginx:1.28`
- the container gets resource requests of `100m` CPU and `64Mi` memory (write the values exactly like this)

Every rollout of this application restarts all of its Pods, so the two changes must go out together: pause the rollout of the Deployment, make both changes, then resume it and wait until the rollout has finished.

The result must be exactly one new revision of the Deployment, not two. When you finish, the Deployment must not be paused and all 3 replicas must run the new template and be ready.

## Hints

### Hint

`kubectl rollout pause deployment/<name>` stops the Deployment from acting on changes to its Pod template. The changes are stored, but no ReplicaSet is created until `kubectl rollout resume`.

### Hint

While it is paused, use the commands you would use anyway: `kubectl set image deployment/notifier app=nginx:1.28` and `kubectl set resources deployment/notifier -c app --requests=cpu=100m,memory=64Mi`. `kubectl get rs` shows that nothing happens yet.

### Hint

After `kubectl rollout resume deployment/notifier`, run `kubectl rollout status deployment/notifier` and then `kubectl rollout history deployment/notifier`: the history must have grown by one line only. If it grew by two, the changes went out separately; reset the task and try again.

## Checks

- Container app of Deployment notifier uses image nginx:1.28
- Container app requests cpu 100m and memory 64Mi
- Deployment notifier is not paused and all 3 replicas run the new template and are ready
- Both changes went out as one rollout: the revision is exactly one higher than before

## Solution

```bash
k -n dep-rolling-04 rollout history deployment/notifier      # revisions 1 and 2

k -n dep-rolling-04 rollout pause deployment/notifier
k -n dep-rolling-04 set image deployment/notifier app=nginx:1.28
k -n dep-rolling-04 set resources deployment/notifier -c app --requests=cpu=100m,memory=64Mi
k -n dep-rolling-04 get rs                                   # no new ReplicaSet yet

k -n dep-rolling-04 rollout resume deployment/notifier
k -n dep-rolling-04 rollout status deployment/notifier
k -n dep-rolling-04 rollout history deployment/notifier      # revisions 1, 2 and 3
```

Why it works: a Deployment creates a new ReplicaSet, and so a new revision, each time it sees a changed Pod template. `rollout pause` sets `spec.paused: true`, which tells the Deployment controller to store template changes without acting on them. Both `set` commands therefore only edit the stored template. On `rollout resume` the controller compares the template with the current ReplicaSet once, finds it different, and creates a single new ReplicaSet that carries both changes: one rollout, one revision. Without the pause, `set image` would have started a rollout and `set resources` a second one right behind it. A single `kubectl edit` that changes both fields in one save also produces one revision; pausing is what makes it possible with several separate commands.
