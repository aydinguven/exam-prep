---
id: dep-rolling
title: Deployments and rolling updates
domain: deployment
competency: dep-rolling
order: 2
minutes: 20
---

## The idea

You rarely run a bare Pod, because nothing replaces it when it dies. A **ReplicaSet** keeps a fixed number of identical Pods alive. A **Deployment** manages ReplicaSets for you, so you can ship a new version without stopping the old one first.

The chain is Deployment, ReplicaSet, Pods. The Deployment holds a **Pod template** (`spec.template`). When the template changes, the Deployment creates a new ReplicaSet for it, scales that up and scales the old one down, a few Pods at a time. That is a **rollout**, and each ReplicaSet is one **revision**. Old ReplicaSets stay behind at 0 replicas, which is what a rollback uses.

Only a template change starts a rollout: image, env, resources, probes, Pod labels. Changing `replicas` or the strategy does not.

## Create and inspect

```bash
kubectl create deployment web --image=nginx:1.27 --replicas=4
kubectl create deployment web --image=nginx:1.27 --replicas=4 --dry-run=client -o yaml > web.yaml

kubectl get deploy,rs,pods -l app=web     # the whole chain
kubectl get deploy web -o wide            # CONTAINERS column: the container name
```

`--dry-run=client -o yaml` prints the manifest without creating anything: the quickest way to get YAML to edit.

## Roll out a change

```bash
kubectl set image deployment/web nginx=nginx:1.28    # <container>=<image>
kubectl set env deployment/web LOG_LEVEL=debug
kubectl set resources deployment/web --requests=cpu=100m,memory=64Mi
kubectl edit deployment web                          # anything else

kubectl rollout status deployment/web                # waits until done, or reports failure
```

Each of these commands changes the template, so each starts its own rollout.

## Control the pace

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  annotations:
    kubernetes.io/change-cause: "first release"   # shown by rollout history
spec:
  replicas: 4
  revisionHistoryLimit: 10        # old ReplicaSets kept for rollback (default 10)
  progressDeadlineSeconds: 600    # report a stuck rollout after this long (default 600)
  minReadySeconds: 5              # a new Pod must stay ready this long to count (default 0)
  strategy:
    type: RollingUpdate           # the default
    rollingUpdate:
      maxSurge: 1                 # Pods allowed above replicas during the update
      maxUnavailable: 0           # Pods allowed to be missing during the update
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
```

| Field | What to remember |
|---|---|
| `maxSurge` | Number or percentage, rounded up. Default 25%. |
| `maxUnavailable` | Number or percentage, rounded down. Default 25%. Both cannot be 0. |
| `minReadySeconds` | Slows the rollout so a Pod that crashes after a few seconds is caught. |
| `progressDeadlineSeconds` | Only sets the condition `Progressing=False`, reason `ProgressDeadlineExceeded`. Nothing is rolled back for you. |
| `revisionHistoryLimit` | `0` keeps no history, so no undo is possible. |

With 4 replicas, `maxSurge: 1` and `maxUnavailable: 0`, there are never fewer than 4 ready Pods and never more than 5 Pods. Pods are replaced one by one.

## History and rollback

```bash
kubectl annotate deployment web kubernetes.io/change-cause="nginx 1.28"
kubectl rollout history deployment/web                 # REVISION and CHANGE-CAUSE
kubectl rollout history deployment/web --revision=2    # the Pod template of that revision
kubectl rollout undo deployment/web                    # to the previous revision
kubectl rollout undo deployment/web --to-revision=1    # to a chosen revision
```

The annotation `kubernetes.io/change-cause` on the Deployment is copied to the current revision and fills the CHANGE-CAUSE column. Set it after every change. The `--record` flag in old study material did this for you; it no longer exists.

An undo does not travel back in time. It copies the old template into the Deployment, and the old ReplicaSet becomes the newest revision. With revisions 1, 2, 3, an undo to revision 1 leaves 2, 3 and 4. So read the history before every undo, and note that two plain undos in a row bring you back to where you started.

## Pause, resume, restart

```bash
kubectl rollout pause deployment/web
kubectl set image deployment/web nginx=nginx:1.28
kubectl set resources deployment/web --requests=cpu=100m
kubectl rollout resume deployment/web      # one rollout, one revision for both changes
kubectl rollout restart deployment/web     # new Pods from the same spec
```

While paused, template changes are stored but not rolled out. `rollout restart` replaces every Pod using the normal strategy, for example to pick up a changed ConfigMap. It adds a timestamp annotation to the template, so it creates a revision too.

## Scale and autoscale

```bash
kubectl scale deployment web --replicas=6
kubectl autoscale deployment web --min=2 --max=6 --cpu=70%
kubectl get hpa
```

Scaling changes the current ReplicaSet and creates no revision. `kubectl autoscale` creates a HorizontalPodAutoscaler (API `autoscaling/v2`) that sets `replicas` for you, here to keep average CPU use at 70% of the CPU **request**. It needs CPU requests on the containers and the metrics-server add-on. Older material writes `--cpu-percent=70` for the same thing.

## When a rollout hangs

| Symptom | Cause | Fix |
|---|---|---|
| New Pods in `ImagePullBackOff`, old Pods still serve | Wrong image name or tag | `kubectl rollout undo`, or `set image` with the right tag |
| New Pods `Running` but `0/1` ready | Failing readiness probe | Fix the probe or the app; old Pods keep serving |
| Template changed, no new Pods | Deployment is paused | `kubectl rollout resume` |
| `rollout undo` is refused | Deployment is paused | Resume first |

## Exam traps

- `kubectl set image` needs the container name, not the Deployment name.
- A task that says "ensure the rollout completes" is not done until `kubectl rollout status` returns.
- The revision number after an undo is new. Never assume "revision 1" still exists.
- Annotate the change-cause after the change, not before, or the revision you are leaving gets the new text too.
- `kubectl scale` on a Deployment that has an HPA is overwritten by the HPA.
- `spec.selector` is immutable. Wrong labels mean delete and recreate.

## Find it in the docs

- [Deployments](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
- [Rolling back a Deployment](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#rolling-back-a-deployment)
- [Pausing and resuming a rollout](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#pausing-and-resuming-a-deployment)
- [kubectl rollout](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_rollout/)
- [HorizontalPodAutoscaler walkthrough](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale-walkthrough/)

## Try it

```bash
kubectl create namespace try-rolling
kubectl -n try-rolling create deployment web --image=nginx:1.27 --replicas=3
kubectl -n try-rolling rollout status deployment/web
kubectl -n try-rolling set image deployment/web nginx=nginx:1.28
kubectl -n try-rolling annotate deployment web kubernetes.io/change-cause="nginx 1.28"
kubectl -n try-rolling rollout status deployment/web
kubectl -n try-rolling get rs                            # two ReplicaSets, one at 0
kubectl -n try-rolling set image deployment/web nginx=nginx:9.99
kubectl -n try-rolling get pods                          # one ImagePullBackOff, three still serve
kubectl -n try-rolling rollout undo deployment/web
kubectl -n try-rolling rollout history deployment/web    # revisions 1, 3 and 4
kubectl delete namespace try-rolling
```

Then do the tasks for this topic.
