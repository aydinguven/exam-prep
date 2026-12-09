---
id: obs-logs-02
title: The last words of a crashed container
domain: observability
competency: obs-logs
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: kubectl logs
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_logs/
  - label: Logging architecture
    url: https://kubernetes.io/docs/concepts/cluster-administration/logging/
  - label: Debug running Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/
---

## Task

Work in namespace `obs-logs-02`. Do not change or delete anything in it: this task only collects log output.

1. Pod `settlement` is restarted again and again. Every new container looks healthy for a while and then dies. Just before it dies, the container writes one line that begins with `FATAL`. Get that line from the output of the container instance that ran before the current one, and save it, unchanged, as the only line of `/opt/ckad/obs-logs-02/fatal.log`.
2. Deployment `quotes` runs 2 Pods, which carry the label `app=quotes`. Save the last `15` log lines of each of these Pods (30 lines in total) to `/opt/ckad/obs-logs-02/quotes-tail.log`, exactly as they were written, with nothing added in front of the lines.

## Hints

### Hint

When a container is restarted, `kubectl logs` shows the new instance, which has not failed yet. The kubelet keeps the log of the instance before it. `kubectl logs --help` lists an option for reading that one.

### Hint

`kubectl -n obs-logs-02 logs settlement --previous` (short `-p`) prints the output of the instance that died. Filter the line with `grep` and send it to the file with `>`.

### Hint

`kubectl logs -l <label>` reads the logs of all Pods with that label, but it then prints only the last 10 lines of each Pod unless you say otherwise with `--tail`. Do not add `--prefix`: the lines must stay unchanged.

## Checks

- fatal.log contains only the FATAL line written by the previous container instance
- quotes-tail.log contains no line from another workload and no prefix
- quotes-tail.log contains 30 lines, the last 15 of each Pod labelled app=quotes

## Solution

```bash
k -n obs-logs-02 get pods                          # settlement: RESTARTS keeps growing
k -n obs-logs-02 logs settlement                   # the current instance: no FATAL line yet
k -n obs-logs-02 logs settlement --previous        # the instance before it, with the reason

k -n obs-logs-02 logs settlement --previous | grep '^FATAL' > /opt/ckad/obs-logs-02/fatal.log
cat /opt/ckad/obs-logs-02/fatal.log

k -n obs-logs-02 logs -l app=quotes --tail=15 > /opt/ckad/obs-logs-02/quotes-tail.log
wc -l /opt/ckad/obs-logs-02/quotes-tail.log        # 30
```

Why it works: a container's log belongs to one container instance. After a restart, plain `kubectl logs` reads the new instance, and while that one is still in its healthy phase the error is nowhere to be seen. The kubelet keeps the log of exactly one earlier instance, and `--previous` reads it. (If you look while the Pod shows `CrashLoopBackOff`, the newest instance is the dead one and plain `kubectl logs` shows the line too. `--previous` works at any moment once the container has restarted at least once.) With a label selector, `kubectl logs` goes through every matching Pod, here the two Pods of `quotes` and not the Pod of Deployment `rates`, and defaults to the last 10 lines of each, so `--tail=15` is needed to get 15.
