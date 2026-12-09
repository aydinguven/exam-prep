---
id: obs-logs
title: Container logs
domain: observability
competency: obs-logs
order: 4
minutes: 20
---

## The idea

Kubernetes has no log files for you to configure. A container's log is whatever its main process writes to two streams: **stdout** (normal output) and **stderr** (errors). The container runtime catches both and stores them on the node, and `kubectl logs` fetches them from there through the kubelet. Both streams arrive mixed, in the order they were written.

Three things follow from that:

- Every container has its own log. A Pod with two containers has two logs.
- A log belongs to one container **instance**. When a container is restarted, a new log starts. The kubelet keeps the log of exactly one earlier instance.
- An application that writes to a file inside the container has an empty `kubectl logs`. Nothing reads that file for you.

When the Pod is deleted, its logs are gone.

## One Pod

```bash
kubectl logs web-0                       # the default container (the first one)
kubectl logs web-0 -c auth               # a named container
kubectl logs web-0 --all-containers      # every container of the Pod, one after the other
kubectl logs web-0 --tail=20             # only the last 20 lines
kubectl logs web-0 --since=10m           # only the last 10 minutes (also 30s, 2h)
kubectl logs web-0 --timestamps          # the time in front of every line
kubectl logs web-0 -f                    # follow: keep printing new lines, Ctrl+C stops
kubectl logs web-0 -p                    # --previous: the instance before the last restart
```

In a Pod with several containers, `kubectl logs web-0` prints the first container and a note `Defaulted container ...`. Take that note as a warning that you may be reading the wrong log. Init containers are read the same way, with `-c <name>`.

Flags combine: `kubectl logs web-0 -c auth --tail=50 --timestamps`.

## Many Pods

```bash
kubectl logs -l app=web                            # all Pods with this label
kubectl logs -l app=web --tail=30                  # 30 lines of each Pod
kubectl logs -l app=web --tail=-1                  # everything
kubectl logs -l app=web --prefix                   # [pod/name/container] in front of every line
kubectl logs -l app=web --all-containers --prefix
kubectl logs -f -l app=web --max-log-requests=10   # follow more than 5 Pods at once

kubectl logs deployment/web                        # ONE Pod of the Deployment, chosen for you
kubectl logs deployment/web --all-pods             # all of them, with a prefix
kubectl logs job/report                            # the Pod of a Job
```

Two defaults cost points here. With a selector (`-l`), `kubectl logs` prints only the last **10** lines of each Pod unless you set `--tail`. And `kubectl logs deployment/web` is not "the logs of the Deployment": it picks a single Pod. For all Pods, use the label or `--all-pods`.

`--prefix` changes the lines. Leave it out when a task wants the lines "unchanged".

## A container that restarted

```bash
kubectl get pods                         # RESTARTS above 0
kubectl logs web-0                       # the new instance: often looks clean
kubectl logs web-0 --previous            # the instance that died, with its last words
kubectl describe pod web-0               # Last State: Reason and Exit Code
```

The reason for a crash is at the end of the log of the instance that crashed. Which command shows it depends on the moment:

| STATUS in `kubectl get pods` | `kubectl logs` shows | `kubectl logs --previous` shows |
|---|---|---|
| `Running` after a restart | The new instance, no error yet | The instance that died |
| `CrashLoopBackOff` (waiting for the next try) | The instance that died | The same instance |
| `Running`, RESTARTS 0 | The only instance | An error: there is no previous container |

So `--previous` is the one command that shows the crash at any moment once RESTARTS is above 0. If the container never started (`ImagePullBackOff`, `ContainerCreating`, `Pending`), there is no log at all: read the events with `kubectl describe pod`.

## An application that logs to a file

If the application cannot be changed to write to stdout, add a **sidecar**: a second container in the Pod that shares the log directory through a volume and prints the file to its own stdout. The documented form is an init container with `restartPolicy: Always`, which starts before the application and keeps running beside it.

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: legacy
spec:
  volumes:
  - name: logs
    emptyDir: {}
  initContainers:
  - name: log-tail                       # sidecar: stays up for the life of the Pod
    image: busybox:1.36
    restartPolicy: Always
    command: ["sh", "-c", "tail -n +1 -F /var/log/app/app.log"]
    volumeMounts:
    - name: logs
      mountPath: /var/log/app
  containers:
  - name: app                            # writes to a file, nothing to stdout
    image: busybox:1.36
    command: ["sh", "-c", "while true; do date >> /var/log/app/app.log; sleep 5; done"]
    volumeMounts:
    - name: logs
      mountPath: /var/log/app
```

`kubectl logs legacy -c log-tail` now shows the file. For a single look without changing the Pod, `kubectl exec legacy -c app -- cat /var/log/app/app.log` reads it directly.

## Saving output for an answer

`kubectl logs` prints to your terminal on `cp1`, so the shell does the rest:

```bash
kubectl logs web-0 -c auth > /opt/auth.log                     # the whole log
kubectl logs web-0 -c auth | grep ERROR > /opt/errors.log      # only matching lines
kubectl logs web-0 --previous | tail -n 1 > /opt/last.txt      # the last line before the crash
kubectl logs -l app=web --tail=15 > /opt/tail.log
```

`>` replaces the file, `>>` appends to it. `grep` tells capitals from small letters unless you add `-i`. Check the result with `cat` or `wc -l` before you move on.

## Exam traps

- Forgetting `-c` in a multi-container Pod and saving the wrong container's log.
- Filtering `--all-containers` output with `grep` when the task names one container.
- Believing the 10 lines that `-l` prints are the whole log.
- Reading the clean log of a restarted container and concluding that nothing is wrong. Use `--previous`.
- Adding `--timestamps` or `--prefix` when the file must hold the lines as written.
- Running `kubectl logs` against a Pod whose container never started. Use `kubectl describe`.

## Find it in the docs

- [kubectl logs](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_logs/)
- [Logging architecture](https://kubernetes.io/docs/concepts/cluster-administration/logging/)
- [Sidecar containers](https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/)
- [Debug running Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/)

## Try it

```bash
kubectl create namespace try-logs
kubectl -n try-logs run crash --image=busybox:1.36 -- sh -c 'echo starting; sleep 15; echo "fatal: no config" >&2; exit 1'
kubectl -n try-logs create deployment web --image=nginx:1.27 --replicas=2

kubectl -n try-logs get pod crash -w              # wait for RESTARTS 1, then Ctrl+C
kubectl -n try-logs logs crash                    # only "starting" while the new instance runs
kubectl -n try-logs logs crash --previous --timestamps
kubectl -n try-logs logs crash -p | tail -n 1     # the last words of the instance that died

kubectl -n try-logs logs -l app=web --prefix --tail=3
kubectl -n try-logs logs deployment/web --all-pods --tail=3
kubectl delete namespace try-logs
```

Then do the tasks for this topic.
