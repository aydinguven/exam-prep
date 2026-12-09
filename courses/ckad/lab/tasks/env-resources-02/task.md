---
id: env-resources-02
title: A cache warmer that keeps dying
domain: environment
competency: env-resources
host: cp1
minutes: 8
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Assign memory resources to containers and Pods
    url: https://kubernetes.io/docs/tasks/configure-pod-container/assign-memory-resource/
  - label: Resource management for Pods and containers
    url: https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/
  - label: Debug running Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/
---

## Task

In namespace `env-resources-02`, Deployment `report-cache` runs one Pod with a container named `warmer`. When it starts, the container loads 60 MiB of data into memory (a memory-backed volume at `/dev/shm`) and then waits. It never gets that far: the container keeps restarting.

1. Find the reason Kubernetes gives for the last termination of container `warmer`. Write only that reason, as one word, to the file `/opt/ckad/env-resources-02/reason.txt` on `cp1`.
2. Fix the Deployment by setting the memory limit of container `warmer` to exactly `128Mi`. Leave its requests, its command, its image and its volume as they are.

When you finish, the new Pod must be Ready and its container must stay up.

## Hints

### Hint

The logs of a container that was killed from outside say little. `kubectl -n env-resources-02 describe pod -l app=report-cache` shows `Last State: Terminated` with a `Reason` and an `Exit Code`.

### Hint

The reason is also in `.status.containerStatuses[*].lastState.terminated.reason`. Exit code 137 is 128 + 9: the process got the KILL signal.

### Hint

Files in a memory-backed `emptyDir` live in RAM and count against the memory limit of the container that writes them, so 60 MiB of data does not fit under a limit of `32Mi`. `kubectl set resources` with `-c warmer` and `--limits=memory=128Mi` changes only that value.

## Checks

- reason.txt contains only the termination reason of container warmer
- Container warmer of Deployment report-cache has a memory limit of 128Mi
- The Pod of the newest ReplicaSet is Ready, container warmer has not restarted, and /dev/shm/fill holds all 62914560 bytes

## Solution

```bash
k -n env-resources-02 get pods                                   # CrashLoopBackOff, RESTARTS climbing
k -n env-resources-02 describe pod -l app=report-cache | grep -A4 "Last State"
#    Last State:  Terminated
#      Reason:    OOMKilled
#      Exit Code: 137

k -n env-resources-02 get pod -l app=report-cache \
  -o jsonpath='{.items[0].status.containerStatuses[0].lastState.terminated.reason}' > /opt/ckad/env-resources-02/reason.txt
cat /opt/ckad/env-resources-02/reason.txt                         # OOMKilled

k -n env-resources-02 set resources deployment report-cache -c warmer --limits=memory=128Mi
k -n env-resources-02 rollout status deployment/report-cache
k -n env-resources-02 get pods                                   # 1/1 Running, 0 restarts
k -n env-resources-02 exec deploy/report-cache -- ls -l /dev/shm/fill
```

Why it works: `OOMKilled` means the container went over its memory limit and the kernel killed it, which is why the exit code is 137 and the logs show no error of the application's own. A memory-backed `emptyDir` is a tmpfs, so the 60 MiB the container writes there are charged to its memory just like data it holds in a variable; with a limit of `32Mi` the container is killed every time, and restarting cannot help. Raising the limit to `128Mi` leaves room for the data and the process, and because the limit is part of the Pod template the change rolls out a new Pod that loads its data and stays up. Setting only `--limits` with `-c warmer` keeps the request at `16Mi` and leaves the rest of the Deployment untouched.
