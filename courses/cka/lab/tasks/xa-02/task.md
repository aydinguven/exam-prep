---
id: xa-02
title: A Deployment keeps crashing
domain: troubleshooting
competency: ts-logs
host: cp1
minutes: 6
difficulty: 1
kind: troubleshoot
snapshot: false
docs:
  - label: Debug running Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/
  - label: kubectl logs
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_logs/
---

## Task

Deployment `reporter` in namespace `xa-02` never becomes available. Its Pods restart over and over.

Find the cause and fix the Deployment so that both replicas are ready and stay running.

The container is meant to print `reporter starting` and then sleep for 3600 seconds. Keep the Deployment name, the image `busybox:1.36` and the replica count of 2.

## Hints

### Hint

`kubectl -n xa-02 get pods` shows the status and the restart count. `CrashLoopBackOff` means the container starts, exits, and the kubelet waits longer and longer before each new attempt.

### Hint

A crashed container still has output. `kubectl -n xa-02 logs <pod>` shows the current attempt, `--previous` shows the one before. `kubectl describe pod` shows the exit code under **Last State**. Exit code 127 means "command not found".

### Hint

The command is part of the Pod template. Fix it with `kubectl -n xa-02 edit deployment reporter` and look at `spec.template.spec.containers[0].command`.

## Checks

- Deployment reporter has 2 ready replicas
- Ready Pods run image busybox:1.36 and print reporter starting
- The container process is sleep 3600

## Solution

```bash
k -n xa-02 get pods
k -n xa-02 logs deploy/reporter              # sh: sleeep: not found
k -n xa-02 describe pod -l app=reporter | grep -A4 'Last State'   # Exit Code: 127

k -n xa-02 edit deployment reporter
# change:  "echo reporter starting; sleeep 3600"
# to:      "echo reporter starting; sleep 3600"

k -n xa-02 rollout status deployment/reporter
k -n xa-02 get pods
```

Why it works: the image and the Pod spec are valid, so the container is created and started every time. The shell prints the first line, then fails to find a program called `sleeep` and exits with code 127. A container that exits is restarted by the kubelet with a growing delay, which is what `CrashLoopBackOff` reports. The logs are the only place where the real reason shows up. Editing the Pod template creates a new ReplicaSet whose Pods run the corrected command.
