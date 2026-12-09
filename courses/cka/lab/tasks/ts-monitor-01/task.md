---
id: ts-monitor-01
title: Find the Pod that uses the most CPU
domain: troubleshooting
competency: ts-monitor
host: cp1
minutes: 5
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

Several Pods run in namespace `ts-monitor-01`. Some of them carry the label `tier=render`.

Among the Pods labelled `tier=render` only, find the one that currently uses the most CPU.

Write the name of that Pod, and nothing else, to the file `/opt/cka/ts-monitor-01/top-cpu.txt` on `cp1`.

## Hints

### Hint

Live usage does not come from `kubectl get` or `kubectl describe`. It comes from metrics-server, and the command that reads it is `kubectl top`.

### Hint

`kubectl top pod` accepts the same `-n` and `-l` flags as `kubectl get pods`. Without `-l` you will also see Pods that are not part of the question.

### Hint

`--sort-by=cpu` puts the heaviest Pod first. `--no-headers` removes the title row, so `head -n1` and `awk '{print $1}'` give you just the name. You can also read the name off the screen and use `echo <name> > <file>`.

## Checks

- File /opt/cka/ts-monitor-01/top-cpu.txt exists and is not empty
- The file contains a single Pod name and nothing else
- The name is the tier=render Pod with the highest CPU usage

## Solution

```bash
k -n ts-monitor-01 top pod                       # all Pods: indexer is the heaviest, but has the wrong label
k -n ts-monitor-01 top pod -l tier=render --sort-by=cpu

k -n ts-monitor-01 top pod -l tier=render --sort-by=cpu --no-headers \
  | head -n1 | awk '{print $1}' > /opt/cka/ts-monitor-01/top-cpu.txt

cat /opt/cka/ts-monitor-01/top-cpu.txt           # render-north
```

Why it works: metrics-server collects CPU and memory usage from every kubelet about every 15 seconds and serves it through the Metrics API. `kubectl top pod` reads that API. `-l tier=render` narrows the list to the Pods the task asks about, which matters here because the busiest Pod in the namespace (`indexer`) has a different label. `--sort-by=cpu` sorts from highest to lowest, so the first data row is the answer.
