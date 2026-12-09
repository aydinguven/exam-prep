---
id: dep-rolling-03
title: Roll back to one specific revision
domain: deployment
competency: dep-rolling
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Checking rollout history of a Deployment
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#checking-rollout-history-of-a-deployment
  - label: Rolling back to a previous revision
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-back-to-a-previous-revision
  - label: kubectl rollout undo
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_rollout/kubectl_rollout_undo/
---

## Task

In namespace `dep-rolling-03`, Deployment `billing` has been released three times. Each release recorded a change-cause. The last two releases caused problems, and the team wants the release whose change-cause is `release 1.0: stable baseline` back.

1. Find the revision with that change-cause. Write its revision number, as it is now, to the file `/opt/ckad/dep-rolling-03/revision.txt`: only the number, on one line. Do this before you roll back.
2. Roll Deployment `billing` back to exactly that revision.

When you finish, all 3 replicas must run the Pod template of that revision (its image and its environment variables) and be ready.

## Hints

### Hint

`kubectl -n dep-rolling-03 rollout history deployment/billing` lists every revision with its CHANGE-CAUSE. Add `--revision=<n>` to print the Pod template of one revision, with its image and environment.

### Hint

A plain `kubectl rollout undo` goes to the previous revision only, which is not the one asked for here. The option `--to-revision=<n>` picks any revision in the history.

### Hint

Write the answer file first, for example `echo <n> > /opt/ckad/dep-rolling-03/revision.txt`. After the rollback the history looks different: the revision you rolled back to gets a new, higher number and its old number disappears.

## Checks

- /opt/ckad/dep-rolling-03/revision.txt holds the number the wanted revision had before the rollback
- Container app of Deployment billing uses image nginx:1.27
- Container app has LOG_LEVEL set to warn
- All 3 replicas run the rolled-back template and are ready

## Solution

```bash
k -n dep-rolling-03 rollout history deployment/billing
# REVISION  CHANGE-CAUSE
# 1         release 1.0: stable baseline
# 2         release 1.1: move to nginx 1.28
# 3         release 1.2: debug logging

k -n dep-rolling-03 rollout history deployment/billing --revision=1    # nginx:1.27, LOG_LEVEL=warn
echo 1 > /opt/ckad/dep-rolling-03/revision.txt

k -n dep-rolling-03 rollout undo deployment/billing --to-revision=1
k -n dep-rolling-03 rollout status deployment/billing
k -n dep-rolling-03 rollout history deployment/billing                 # now 2, 3 and 4
```

Why it works: every change to the Pod template creates a ReplicaSet, and each ReplicaSet is one revision that keeps its own copy of the template and of the change-cause. `rollout undo --to-revision=1` copies the template of revision 1 back into the Deployment, which then scales that old ReplicaSet up and the current one down. Without `--to-revision` the undo would have gone to revision 2, which still runs `nginx:1.28`. The rollback does not rewind the history: the ReplicaSet of revision 1 becomes the newest revision, number 4, and number 1 no longer exists. That is why the file had to be written first, and why running `rollout undo` twice does not go two steps back: the second undo returns to where you started.
