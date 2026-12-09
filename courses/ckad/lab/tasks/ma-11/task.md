---
id: ma-11
title: A Deployment stuck in CrashLoopBackOff
domain: observability
competency: obs-debug
host: cp1
minutes: 6
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Debug Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/
  - label: Debug running Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/
---

## Task

In namespace `ma-11`, Deployment `mailer` never becomes available. Its Pods are in `CrashLoopBackOff`.

The container is meant to print `mailer ready` once and then print the date every 30 seconds, forever.

Find the mistake and fix the Deployment so that both replicas run without restarting. Keep the Deployment name, the image `busybox:1.36` and the replica count of 2.

## Hints

### Hint

A container that crashes still leaves output. `kubectl -n ma-11 logs deploy/mailer` shows the latest attempt, and `kubectl -n ma-11 describe pod -l app=mailer` shows the exit code under **Last State**.

### Hint

The message comes from the shell, not from the application: the script handed to `sh -c` cannot be parsed. Print it with `kubectl -n ma-11 get deployment mailer -o jsonpath='{.spec.template.spec.containers[0].args}'`.

### Hint

The `while` loop is closed with `don` where the shell needs `done`. Correct the word with `kubectl -n ma-11 edit deployment mailer` and wait for the rollout.

## Checks

- Deployment mailer has 2 available replicas
- The Pods run image busybox:1.36 and have not restarted
- The container log shows mailer ready and no shell error

## Solution

```bash
k -n ma-11 get pods                            # CrashLoopBackOff, restarts climbing
k -n ma-11 logs deploy/mailer                  # sh: syntax error: unexpected end of file (expecting "done")
k -n ma-11 get deployment mailer -o yaml | grep -A3 'args:'

k -n ma-11 edit deployment mailer
# change:  echo mailer ready; while true; do date; sleep 30; don
# to:      echo mailer ready; while true; do date; sleep 30; done

k -n ma-11 rollout status deployment/mailer
k -n ma-11 logs deploy/mailer
```

Why it works: the image is fine and the Pod spec is valid, so the container starts every time. The shell then reads its script, finds a `while` loop that is never closed, reports a syntax error and exits with a non-zero code. The kubelet restarts a container that exits and waits longer before each attempt, which is the `CrashLoopBackOff` status. Events only say that the container keeps failing; the reason is in the container's own log. Correcting the script changes the Pod template, so the Deployment replaces the Pods with ones that keep running.
