---
id: work-deploy
title: Deployments, rolling updates and rollbacks
domain: workloads
competency: work-deploy
order: 1
minutes: 20
---

## The idea

A Pod on its own is not replaced when it dies. A **ReplicaSet** fixes that: it keeps a given number of identical Pods running, finding them by label. A **Deployment** sits one level higher and manages ReplicaSets for you, so that you can change the application without downtime.

The chain is Deployment → ReplicaSet → Pods. Every time you change the **Pod template** (`spec.template`: image, env, probes, resources...), the Deployment creates a new ReplicaSet, scales it up and scales the old one down. Each ReplicaSet is one **revision**. Old ReplicaSets are kept at 0 replicas, which is what makes a rollback possible. Changing only `replicas` does not touch the template, so it creates no revision.

You almost never create a ReplicaSet directly. You do need to recognise one, because errors such as "Pods are not being created" show up on the ReplicaSet, not on the Deployment.

## Create and inspect

```bash
kubectl create deployment web --image=nginx:1.27 --replicas=3
kubectl create deployment web --image=nginx:1.27 --replicas=3 --dry-run=client -o yaml > web.yaml

kubectl get deploy,rs,pods -l app=web      # the whole chain
kubectl describe deployment web            # strategy, conditions, events
```

`--dry-run=client -o yaml` prints the object without creating it. It is the fastest way to get correct YAML that you then edit.

## The update strategy

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 4
  revisionHistoryLimit: 10       # how many old ReplicaSets to keep (default 10)
  strategy:
    type: RollingUpdate          # default; the other type is Recreate
    rollingUpdate:
      maxSurge: 1                # extra Pods allowed above replicas
      maxUnavailable: 0          # Pods allowed to be missing below replicas
  selector:
    matchLabels:
      app: web                   # must match the template labels; cannot be changed later
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
```

| Setting | Meaning |
|---|---|
| `RollingUpdate` | Replace Pods step by step. No downtime if the app has a readiness probe. |
| `Recreate` | Delete all old Pods, then start the new ones. Short downtime. Use it when two versions must never run together. Has no `rollingUpdate` block. |
| `maxSurge` | Number or percentage (rounded up). Default 25%. |
| `maxUnavailable` | Number or percentage (rounded down). Default 25%. Both cannot be 0. |

With 4 replicas, `maxSurge: 1` and `maxUnavailable: 0`, there are never fewer than 4 ready Pods and never more than 5 in total.

## Update, watch, undo

```bash
kubectl set image deployment/web nginx=nginx:1.28     # <container>=<image>
kubectl rollout status deployment/web                 # blocks until finished or failed
kubectl rollout history deployment/web                # list of revisions
kubectl rollout history deployment/web --revision=2   # the Pod template of one revision
kubectl rollout undo deployment/web                   # back to the previous revision
kubectl rollout undo deployment/web --to-revision=1   # back to a specific one
kubectl rollout restart deployment/web                # new Pods, same template
```

The CHANGE-CAUSE column of `rollout history` shows the annotation `kubernetes.io/change-cause`. Set it yourself after a change:

```bash
kubectl annotate deployment web kubernetes.io/change-cause="upgrade to 1.28"
```

An undo does not delete history. It re-activates an old ReplicaSet and gives it a new, higher revision number: after an undo from 2 you have revisions 2 and 3, and revision 1 is gone because 3 is the same template.

## Pause and resume

```bash
kubectl rollout pause deployment/web
kubectl set image deployment/web nginx=nginx:1.28
kubectl set resources deployment/web --limits=cpu=200m
kubectl rollout resume deployment/web        # one rollout for both changes
```

While paused, changes to the template are saved but nothing is rolled out. This is useful to bundle several changes. A paused Deployment cannot be undone until you resume it.

## Scale

```bash
kubectl scale deployment web --replicas=5
kubectl scale deployment web --replicas=0     # stop everything, keep the object
```

## When a rollout hangs

| Symptom | Cause | Fix |
|---|---|---|
| `rollout status` waits forever, new Pods `ImagePullBackOff` | Wrong image name or tag | `kubectl rollout undo` or `set image` with the right tag |
| New Pods `Running` but `0/1` ready | Readiness probe fails | Fix the probe or the app; old Pods keep serving meanwhile |
| Image changed but no new Pods | Deployment is paused | `kubectl rollout resume` |
| Deployment shows `0/3`, no Pods at all | ReplicaSet cannot create Pods (quota, admission) | `kubectl describe rs` and read the events |

A rollout that makes no progress for `spec.progressDeadlineSeconds` (default 600) gets the condition `Progressing=False` with the reason `ProgressDeadlineExceeded`, and `kubectl rollout status` then ends with an error. Nothing is rolled back for you. `spec.minReadySeconds` (default 0) is how long a new Pod must stay ready before it counts as available.

## Exam traps

- `kubectl set image` needs the **container name**, not the Deployment name. Look it up with `kubectl get deploy web -o wide` (CONTAINERS column).
- Switching from `Recreate` to `RollingUpdate` with `kubectl edit` works, but switching to `Recreate` fails unless you also delete the `rollingUpdate` block.
- `spec.selector` is immutable. If the labels are wrong, delete and recreate the Deployment.
- The `--record` flag from old study material is gone. Use the `kubernetes.io/change-cause` annotation.
- After a change, always run `kubectl rollout status`. A task that says "ensure the update completes" is not done while old Pods still exist.

## Find it in the docs

- [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- [ReplicaSet](https://kubernetes.io/docs/concepts/workloads/controllers/replicaset/)
- [kubectl rollout](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_rollout/)

## Try it

```bash
kubectl create namespace try-deploy
kubectl -n try-deploy create deployment web --image=nginx:1.27 --replicas=3
kubectl -n try-deploy get deploy,rs,pods
kubectl -n try-deploy set image deployment/web nginx=nginx:1.28
kubectl -n try-deploy rollout status deployment/web
kubectl -n try-deploy get rs                      # two ReplicaSets, one at 0
kubectl -n try-deploy rollout history deployment/web
kubectl -n try-deploy rollout undo deployment/web
kubectl delete namespace try-deploy
```

Then do the tasks for this topic.
