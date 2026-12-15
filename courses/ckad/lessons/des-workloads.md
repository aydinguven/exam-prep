---
id: des-workloads
title: Choose and use the right workload resource
domain: design
competency: des-workloads
order: 2
minutes: 24
---

## The idea

A Pod on its own is not replaced when it dies or its node fails. A **workload resource** is a controller that creates Pods from a template (`spec.template`) and keeps doing so. Which one you use depends on what the application needs. Exam tasks often describe the need and expect you to pick the kind.

## Which one

| The application needs | Resource | Fastest way to create it |
|---|---|---|
| N identical, interchangeable replicas, rolling updates | **Deployment** | `kubectl create deployment` |
| Replicas with a stable name (`db-0`, `db-1`) and their own storage | **StatefulSet** | Deployment YAML, edited |
| Exactly one Pod on every node (log or metrics agent) | **DaemonSet** | Deployment YAML, edited |
| Work that runs once and ends | **Job** | `kubectl create job` |
| The same work on a schedule | **CronJob** | `kubectl create cronjob` |
| A quick test or a debug shell | bare **Pod** | `kubectl run` |

A bare Pod is almost never the answer for an application: nothing recreates it. A ReplicaSet is what a Deployment uses underneath; you do not create one yourself.

## Deployment, DaemonSet, StatefulSet

```bash
kubectl create deployment web --image=nginx:1.27 --replicas=3
kubectl create deployment web --image=nginx:1.27 --dry-run=client -o yaml > web.yaml
```

`--dry-run=client -o yaml` prints the manifest without creating anything. There is no `kubectl create daemonset` or `statefulset`, so that Deployment manifest is also the skeleton for the other two.

For a DaemonSet: change `kind`, delete `replicas`, `strategy` and `status`.

```yaml
apiVersion: apps/v1
kind: DaemonSet
metadata:
  name: agent
spec:                          # no replicas: one Pod per eligible node
  selector:
    matchLabels:
      app: agent
  template:
    metadata:
      labels:
        app: agent             # must match the selector
    spec:
      containers:
      - name: agent
        image: nginx:1.27
```

A **taint** on a node keeps Pods away unless they carry a matching **toleration**. A DaemonSet skips nodes whose taints its Pods do not tolerate. In the lab that means `w1` and `w2` but not `cp1`. "Run it on every node, including the control plane" needs this under `spec.template.spec`, at the same level as `containers`:

```text
      tolerations:
      - key: node-role.kubernetes.io/control-plane
        operator: Exists           # any value; Equal (the default) also needs value:
        effect: NoSchedule
```

The opposite, "only on nodes with the label `disk=ssd`", is `nodeSelector: {disk: ssd}` at the same place.

For a StatefulSet: change `kind`, delete `strategy` and `status`, and add `serviceName` under `spec`. It names a **headless Service** (`clusterIP: None`), which must exist and gives every Pod its own DNS name.

```yaml
apiVersion: v1
kind: Service
metadata:
  name: db
spec:
  clusterIP: None                  # headless
  selector:
    app: db
  ports:
  - port: 6379
---
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: db
spec:
  serviceName: db                  # the headless Service
  replicas: 2
  selector:
    matchLabels:
      app: db
  template:
    metadata:
      labels:
        app: db
    spec:
      containers:
      - name: redis
        image: redis:7
        volumeMounts:
        - name: data               # the name of the claim template
          mountPath: /data
  volumeClaimTemplates:            # one PVC per Pod: data-db-0, data-db-1
  - metadata:
      name: data
    spec:
      accessModes: ["ReadWriteOnce"]
      storageClassName: local-path
      resources:
        requests:
          storage: 1Gi
```

The Pods are named `db-0` and `db-1`, are created in that order and keep their name and their claim when they are replaced. Each is reachable as `db-0.db.<namespace>.svc.cluster.local`. `kubectl scale statefulset db --replicas=3` and `kubectl rollout status statefulset/db` work as for a Deployment. Scaling down or deleting the StatefulSet does not delete the PVCs.

## Job

```bash
kubectl create job report --image=busybox:1.36 -- sh -c "echo report done"
kubectl get jobs                      # COMPLETIONS 1/1
kubectl logs job/report
```

The flags stop there. For the fields below, add `--dry-run=client -o yaml` and edit.

| Field (under `spec`) | Meaning | Default |
|---|---|---|
| `completions` | Pods that must end successfully | 1 |
| `parallelism` | Pods running at the same time | 1 |
| `backoffLimit` | Failures tolerated before the Job is `Failed` | 6 |
| `activeDeadlineSeconds` | Time limit for the whole Job; then its Pods are killed | none |
| `ttlSecondsAfterFinished` | Delete the finished Job and its Pods after this long | never |

The Pod template of a Job must have `restartPolicy: Never` (a failed Pod is replaced by a new one) or `OnFailure` (the container restarts in the same Pod). `Always` is rejected.

## CronJob

```bash
kubectl create cronjob report --image=busybox:1.36 --schedule="*/5 * * * *" -- sh -c "date"
kubectl create job report-now --from=cronjob/report     # one run right now
kubectl patch cronjob report -p '{"spec":{"suspend":true}}'
```

A CronJob creates a Job at every scheduled time, and the Job creates the Pods. The manifest is three specs inside each other:

```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: report
spec:
  schedule: "*/5 * * * *"            # minute hour day-of-month month day-of-week
  concurrencyPolicy: Forbid          # Allow (default), Forbid: skip, Replace: kill the old run
  startingDeadlineSeconds: 60        # a run that is later than this is skipped
  successfulJobsHistoryLimit: 3      # finished Jobs to keep (default 3)
  failedJobsHistoryLimit: 1          # default 1
  suspend: false                     # true stops new runs
  jobTemplate:
    spec:                            # a Job spec
      completions: 2
      parallelism: 2
      backoffLimit: 3
      activeDeadlineSeconds: 120
      ttlSecondsAfterFinished: 300
      template:
        spec:                        # a Pod spec
          restartPolicy: OnFailure
          containers:
          - name: report
            image: busybox:1.36
            command: ["sh", "-c", "date; echo report done"]
```

Schedule examples: `*/5 * * * *` every 5 minutes, `0 * * * *` every hour, `30 2 * * *` daily at 02:30, `0 8 * * 1-5` weekdays at 08:00. Times follow the time zone of the control plane (normally UTC) unless `spec.timeZone` is set.

## Exam traps

| Symptom | Cause | Fix |
|---|---|---|
| `unknown field "spec.replicas"` when applying a DaemonSet | Left over from the Deployment skeleton | Delete `replicas` and `strategy` |
| DaemonSet shows DESIRED 2 on three nodes | The control plane taint | Intended, or add a toleration if the task wants all nodes |
| Job rejected with an error about `restartPolicy` | It is missing or `Always` (template copied from a Deployment) | Set `Never` or `OnFailure` |
| Changing a Job's image fails with "field is immutable" | A Job's template cannot change | Delete the Job and create it again |
| CronJob settings have no effect | `concurrencyPolicy` or a history limit placed inside `jobTemplate` | They belong directly under the CronJob's `spec` |
| CronJob never starts a Job | `suspend: true`, or `startingDeadlineSeconds` below 10 | Resume it, use a larger deadline |

- Quote the schedule on the command line: `--schedule="*/5 * * * *"`. Unquoted, the shell expands the stars.
- "Runs to completion" in a task means a Job, not a Deployment whose container exits (that gives `CrashLoopBackOff`).

## Find it in the docs

- [Workloads](https://kubernetes.io/docs/concepts/workloads/)
- [Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/)
- [CronJob](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/)
- [DaemonSet](https://kubernetes.io/docs/concepts/workloads/controllers/daemonset/)
- [StatefulSet](https://kubernetes.io/docs/concepts/workloads/controllers/statefulset/)
- [Taints and tolerations](https://kubernetes.io/docs/concepts/scheduling-eviction/taint-and-toleration/)

## Try it

```bash
kubectl create namespace try-workloads
kubectl -n try-workloads create job once --image=busybox:1.36 -- sh -c 'echo done'
kubectl -n try-workloads create cronjob tick --image=busybox:1.36 --schedule="*/1 * * * *" -- date
kubectl -n try-workloads create job tick-now --from=cronjob/tick
kubectl -n try-workloads get cronjob,job,pod
kubectl -n try-workloads logs job/tick-now

# Deployment skeleton turned into a DaemonSet
kubectl -n try-workloads create deployment agent --image=nginx:1.27 --dry-run=client -o yaml \
  | sed -e 's/kind: Deployment/kind: DaemonSet/' -e '/replicas:/d' -e '/strategy:/d' -e '/status:/d' \
  | kubectl -n try-workloads apply -f -
kubectl -n try-workloads get daemonset agent      # DESIRED 2: the workers, not cp1
kubectl -n try-workloads get pods -o wide
kubectl delete namespace try-workloads
```

Then do the tasks for this topic.
