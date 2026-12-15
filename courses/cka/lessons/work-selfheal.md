---
id: work-selfheal
title: Self-healing workloads
domain: workloads
competency: work-selfheal
order: 3
minutes: 28
---

## The idea

Kubernetes repairs applications at two levels.

- **Inside a Pod**, the kubelet on the node restarts containers that exit or fail a health check. The Pod stays the same object on the same node.
- **Across Pods**, a controller (Deployment, DaemonSet, StatefulSet, Job) creates replacement Pods when Pods disappear, for example because a node died.

A bare Pod only gets the first level. If its node is lost, it is gone. That is why real workloads are always created through a controller.

## Probes: how the kubelet knows a container is healthy

| Probe | Question it answers | When it fails |
|---|---|---|
| `livenessProbe` | Is the process stuck? | The container is restarted. |
| `readinessProbe` | Can it take traffic right now? | The Pod is removed from Service endpoints. No restart. |
| `startupProbe` | Has it finished starting? | The other two wait until it succeeds once; if it never does, the container is restarted. |

Each probe uses one check: `httpGet` (status 200-399 is success), `tcpSocket` (port opens), `exec` (command exits 0) or `grpc`. Timing fields: `initialDelaySeconds` (default 0), `periodSeconds` (10), `timeoutSeconds` (1), `failureThreshold` (3), `successThreshold` (1).

Probes cannot be set with an imperative command. Generate the YAML, then add them under the container.

## One Pod with everything

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: web
spec:
  restartPolicy: Always            # Always (default) | OnFailure | Never
  volumes:
  - name: logs
    emptyDir: {}
  initContainers:
  - name: wait-for-dns             # ordinary init container: must finish before the next starts
    image: busybox:1.36
    command: ["sh", "-c", "until nslookup kubernetes.default.svc.cluster.local; do sleep 2; done"]
  - name: log-shipper              # native sidecar: an init container that keeps running
    image: busybox:1.36
    restartPolicy: Always
    command: ["sh", "-c", "tail -F /logs/access.log"]
    volumeMounts:
    - name: logs
      mountPath: /logs
  containers:
  - name: nginx
    image: nginx:1.27
    volumeMounts:
    - name: logs
      mountPath: /var/log/nginx
    startupProbe:                  # up to 30 x 5s to start
      httpGet:
        path: /
        port: 80
      failureThreshold: 30
      periodSeconds: 5
    readinessProbe:
      httpGet:
        path: /
        port: 80
      initialDelaySeconds: 5
      periodSeconds: 10
    livenessProbe:
      tcpSocket:
        port: 80
      initialDelaySeconds: 15
      periodSeconds: 20
```

**Init containers** run one after another before the app containers, and each must exit successfully. Use them to wait for a dependency or prepare files. A **native sidecar** is an init container with `restartPolicy: Always` (stable since v1.33): it starts in order, keeps running next to the app, may have probes, and is stopped after the main containers. Unlike a second regular container, it does not keep a Job from completing.

`restartPolicy` belongs to the Pod and applies to all its containers. Deployments, DaemonSets and StatefulSets only allow `Always`; Jobs need `OnFailure` or `Never`. Restarts are delayed with a growing back-off, which you see as `CrashLoopBackOff`.

## Which controller for which job

| Controller | Use it for | Create it with |
|---|---|---|
| Deployment (via ReplicaSet) | Stateless apps, N identical Pods | `kubectl create deployment` |
| DaemonSet | One Pod on every (or every selected) node: log agents, CNI | Deployment YAML: change `kind`, remove `replicas` and `strategy` |
| StatefulSet | Pods that need a stable name (`db-0`, `db-1`) and their own PVC each | YAML from the docs; needs `serviceName` of a headless Service and optionally `volumeClaimTemplates` |
| Job | Run to completion once | `kubectl create job j --image=busybox:1.36 -- sh -c "..."` |
| CronJob | A Job on a schedule | `kubectl create cronjob c --image=busybox:1.36 --schedule="*/5 * * * *" -- sh -c "..."` |

A DaemonSet only reaches tainted nodes (such as the control plane) if its Pod template has a matching toleration. It goes under `spec.template.spec`, next to `containers`:

```text
      tolerations:
      - key: node-role.kubernetes.io/control-plane
        operator: Exists
        effect: NoSchedule
```

A StatefulSet has no generator either. Start from Deployment YAML: change `kind`, remove `strategy`, add `serviceName` and, for storage per Pod, `volumeClaimTemplates`:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: db
spec:
  clusterIP: None                  # headless: DNS returns the Pod IPs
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
  serviceName: db                  # the headless Service; it must exist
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

The Pods are `db-0` and `db-1`. They are created in that order, removed in reverse, and keep their name and their claim when they are replaced. Each has the DNS name `db-0.db.<namespace>.svc.cluster.local`. `kubectl scale`, `kubectl rollout status` and `kubectl rollout undo` take `statefulset/db` as they take a Deployment. Scaling down or deleting the StatefulSet does not delete the PVCs.

A CronJob with the Job settings that tasks ask for:

```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: report
spec:
  schedule: "*/15 * * * *"         # minute hour day-of-month month day-of-week
  concurrencyPolicy: Forbid        # skip a run while the last one still runs. Allow (default), Replace
  startingDeadlineSeconds: 60      # a run that could not start within 60 s is skipped
  suspend: false                   # true pauses the schedule
  successfulJobsHistoryLimit: 3
  failedJobsHistoryLimit: 1
  jobTemplate:
    spec:
      completions: 4               # successful Pods needed
      parallelism: 2               # Pods at the same time
      backoffLimit: 3              # retries before the Job is Failed (default 6)
      activeDeadlineSeconds: 120   # hard time limit for the whole Job
      ttlSecondsAfterFinished: 300 # delete the finished Job and its Pods after 5 minutes
      template:
        spec:
          restartPolicy: Never
          containers:
          - name: report
            image: busybox:1.36
            command: ["sh", "-c", "date; echo done"]
```

Run a CronJob now, without waiting: `kubectl create job test --from=cronjob/report`.

## PodDisruptionBudget

A PodDisruptionBudget (PDB) limits how many Pods of an application may be taken down **voluntarily** at once, mainly by `kubectl drain`. It does not protect against crashes.

```bash
kubectl create poddisruptionbudget web-pdb --selector=app=web --min-available=2
kubectl create poddisruptionbudget web-pdb --selector=app=web --max-unavailable=1
```

If a drain hangs with `Cannot evict pod as it would violate the pod's disruption budget`, the PDB allows zero disruptions: scale the app up or relax the budget.

## Reading the symptoms

| Symptom | Cause | Where to look |
|---|---|---|
| `Running` but `0/1` READY, no restarts | Readiness probe failing | `kubectl describe pod`, events `Readiness probe failed` |
| RESTARTS keeps growing | Liveness probe failing, or the process exits | `describe pod` events, `kubectl logs --previous` |
| `Init:0/1` forever | An init container does not finish | `kubectl logs <pod> -c <init-container>` |
| Job never completes | Pods fail; `backoffLimit` not yet reached | `kubectl describe job`, logs of the failed Pods |

## Exam traps

- A liveness probe with a wrong port or path kills a healthy app in a loop. Check the port against what the container really listens on.
- Probes go under the **container**, not under the Pod `spec`.
- `kubectl create cronjob` writes `restartPolicy: OnFailure`. If the task says `Never`, change it.
- A CronJob has three nested `spec` levels: CronJob, Job, Pod. Put each field at the right one.
- There is no `kubectl create daemonset` and no `kubectl create statefulset`.

## Find it in the docs

- [Configure liveness, readiness and startup probes](https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/)
- [Sidecar containers](https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/)
- [DaemonSet](https://kubernetes.io/docs/concepts/workloads/controllers/daemonset/)
- [Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/) and [CronJob](https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/)
- [Specifying a disruption budget](https://kubernetes.io/docs/tasks/run-application/configure-pdb/)

## Try it

```bash
kubectl create namespace try-heal
kubectl -n try-heal create deployment web --image=nginx:1.27 --replicas=2
kubectl -n try-heal get pods -o wide
kubectl -n try-heal delete pod -l app=web --wait=false    # the ReplicaSet replaces them
kubectl -n try-heal get pods
kubectl -n try-heal create job once --image=busybox:1.36 -- sh -c "echo hello"
kubectl -n try-heal get jobs,pods
kubectl -n try-heal logs job/once
kubectl get ds -A                                         # the cluster's own DaemonSets
kubectl delete namespace try-heal
```

Then do the tasks for this topic.
