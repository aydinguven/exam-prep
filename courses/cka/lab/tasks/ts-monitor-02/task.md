---
id: ts-monitor-02
title: A container keeps getting killed
domain: troubleshooting
competency: ts-monitor
host: cp1
minutes: 8
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Resource management for Pods and containers
    url: https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/
  - label: Assign memory resources to containers and Pods
    url: https://kubernetes.io/docs/tasks/configure-pod-container/assign-memory-resource/
---

## Task

In namespace `ts-monitor-02` the Pod of Deployment `ledger` has two containers and never stays healthy for long.

1. Find out which container is being terminated and for what reason.
2. The application team confirms that this container really needs more memory than it is allowed. Change the Deployment so that this container has a memory limit of `256Mi`.

Do not change images, commands, or the resources of the other container. When you finish, the Deployment must have 1 ready replica whose containers have not restarted.

## Hints

### Hint

`kubectl get pods` shows the restart count and a status. `kubectl describe pod` shows, per container, a **Last State** block with a **Reason** and an **Exit Code**. Read both containers.

### Hint

Reason `OOMKilled` with exit code `137` means the container tried to use more memory than `resources.limits.memory` and the kernel killed it. The limit is in the same `describe` output, under **Limits**.

### Hint

You do not need an editor: `kubectl set resources deployment <name> -c <container> --limits=memory=<value>` changes one container. Without `-c` it would change every container.

## Checks

- In Deployment ledger, container warmer has a memory limit of 256Mi and container api still has 64Mi
- Deployment ledger has 1 ready replica and the warmer container logged cache warm
- No container of the ledger Pod has restarted or been OOMKilled

## Solution

```bash
k -n ts-monitor-02 get pods                      # RESTARTS climbing, status OOMKilled or CrashLoopBackOff
k -n ts-monitor-02 describe pod -l app=ledger    # container warmer: Last State Terminated, Reason OOMKilled, Exit Code 137, Limits memory 20Mi

k -n ts-monitor-02 set resources deployment ledger -c warmer --limits=memory=256Mi
k -n ts-monitor-02 rollout status deployment ledger

k -n ts-monitor-02 get pods                      # 2/2 Running, 0 restarts
k -n ts-monitor-02 top pod --containers          # after a minute: warmer uses well above 20Mi
```

Why it works: a memory limit is a hard ceiling enforced by the Linux kernel. When a container goes over it, the kernel's out-of-memory killer ends the process, the kubelet records `OOMKilled` (exit code 137) and restarts the container, and the Pod ends up in `CrashLoopBackOff`. The container here needs more than its 20Mi limit as soon as it starts, so only a higher limit helps. `kubectl set resources` edits the Pod template, which makes the Deployment roll out a new Pod with the new limit. The memory request was left alone: the request is what the scheduler reserves, the limit is what the kernel enforces.
