---
id: obs-monitor-01
title: Find the Pods that use the most CPU and memory
domain: observability
competency: obs-monitor
host: cp1
minutes: 4
difficulty: 1
kind: build
snapshot: false
docs:
  - label: kubectl top pod
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_top/kubectl_top_pod/
  - label: Resource metrics pipeline
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/resource-metrics-pipeline/
---

## Task

Five Pods run in namespace `obs-monitor-01`. The team wants to know which of them are the heavy ones right now.

1. Write the name of the Pod that currently uses the most CPU to `/opt/ckad/obs-monitor-01/cpu.txt`.
2. Write the name of the Pod that currently uses the most memory to `/opt/ckad/obs-monitor-01/memory.txt`.

Each file must contain only the Pod name, on one line.

## Hints

### Hint

The cluster has metrics-server installed, so `kubectl top` works. `kubectl -n obs-monitor-01 top pods` shows the current CPU and memory use of every Pod in the namespace.

### Hint

You do not have to compare the numbers yourself: `kubectl top pods` has a `--sort-by` option that takes `cpu` or `memory` and puts the highest value first.

### Hint

`kubectl -n obs-monitor-01 top pods --sort-by=cpu --no-headers | head -n1` prints the line of the heaviest Pod. Write the first word of that line to the file, for example with `echo <name> > /opt/ckad/obs-monitor-01/cpu.txt`.

## Checks

- cpu.txt contains only the name of the Pod that uses the most CPU
- memory.txt contains only the name of the Pod that uses the most memory

## Solution

```bash
k -n obs-monitor-01 top pods --sort-by=cpu
k -n obs-monitor-01 top pods --sort-by=memory

k -n obs-monitor-01 top pods --sort-by=cpu --no-headers | head -n1 | awk '{print $1}' > /opt/ckad/obs-monitor-01/cpu.txt
k -n obs-monitor-01 top pods --sort-by=memory --no-headers | head -n1 | awk '{print $1}' > /opt/ckad/obs-monitor-01/memory.txt
cat /opt/ckad/obs-monitor-01/cpu.txt /opt/ckad/obs-monitor-01/memory.txt
```

The answers are `thumbnailer` (about 200m CPU) and `session-cache` (about 100Mi memory).

Why it works: metrics-server collects the CPU and memory use of every container from the kubelets and offers it through the Metrics API, which is what `kubectl top` reads. `--sort-by=cpu` and `--sort-by=memory` sort from high to low, so the first line is the answer, and `--no-headers` removes the title line so that `head -n1` gives a Pod and not the column names. CPU is shown in millicores (`200m` is a fifth of one core) and memory in mebibytes. The numbers are a recent sample, not a live reading, and a Pod that was created less than a minute ago may not be listed yet.
