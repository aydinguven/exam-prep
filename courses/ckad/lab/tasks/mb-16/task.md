---
id: mb-16
title: The output and exit code of a failed run
domain: observability
competency: obs-logs
host: cp1
minutes: 5
difficulty: 1
kind: build
snapshot: false
docs:
  - label: kubectl logs
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_logs/
  - label: Debug running Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/
---

## Task

In namespace `mb-16`, Pod `depot-scanner` is restarted again and again. Do not change or delete it: this task only collects information.

1. Save the complete output of the container instance of `scanner` that ran before the current one to `/opt/ckad/mb-16/previous.log`, exactly as it was written (no timestamps, no prefixes).
2. Write the exit code with which container `scanner` last terminated to `/opt/ckad/mb-16/exit-code.txt`: only the number, on one line.

## Hints

### Hint

Plain `kubectl logs` reads the current container instance. `kubectl logs --help` lists an option for the instance before it.

### Hint

`kubectl -n mb-16 logs depot-scanner --previous` (short `-p`) prints the output of the earlier instance. Redirect it with `>` into the file.

### Hint

The exit code is part of the Pod's status. `kubectl -n mb-16 describe pod depot-scanner` shows it under `Last State: Terminated`, and `kubectl get pod -o jsonpath` can read it from `status.containerStatuses[*].lastState.terminated.exitCode`.

## Checks

- previous.log holds the complete output of an earlier run of container scanner, unchanged
- exit-code.txt holds only the last exit code of container scanner

## Solution

```bash
k -n mb-16 get pod depot-scanner                   # RESTARTS keeps growing
k -n mb-16 logs depot-scanner --previous > /opt/ckad/mb-16/previous.log
cat /opt/ckad/mb-16/previous.log

k -n mb-16 describe pod depot-scanner | grep -A 4 'Last State'    # Exit Code: 4
k -n mb-16 get pod depot-scanner \
  -o jsonpath='{.status.containerStatuses[?(@.name=="scanner")].lastState.terminated.exitCode}' \
  > /opt/ckad/mb-16/exit-code.txt
cat /opt/ckad/mb-16/exit-code.txt                  # 4
```

Why it works: the kubelet keeps the log of the current container instance and of exactly one instance before it, and `--previous` reads that earlier one. Each run of `scanner` prints the same three lines and then exits, so the previous instance holds the complete output even while the current one is still in its first seconds and has printed only part of it. The exit code is not in the log at all: the code in the last line (`DS-509`) is just text. The kubelet records how each container instance ended in the Pod's status, under `lastState.terminated` for the instance that ended last; `describe` shows the same as `Last State`. The `jsonpath` output has no newline at the end, which is fine for a file that holds one number.
