---
id: xa-13
title: Find the Pod that burns the most CPU
domain: troubleshooting
competency: ts-monitor
host: cp1
minutes: 5
difficulty: 1
kind: troubleshoot
snapshot: false
docs:
  - label: kubectl top pod
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_top/kubectl_top_pod/
  - label: Resource metrics pipeline
    url: https://kubernetes.io/docs/tasks/debug/debug-cluster/resource-metrics-pipeline/
---

## Task

Users complain that the backend in namespace `xa-13` is slow.

Among the Pods in namespace `xa-13` that carry the label `tier=backend`, find the one that currently uses the most CPU.

Write the name of that Pod, and nothing else, to the file `/opt/cka/xa-13/top-pod.txt` on `cp1`.

## Hints

### Hint

The metrics-server add-on collects live CPU and memory figures. `kubectl top pod` shows them.

### Hint

`kubectl top pod` takes a namespace, a label selector (`-l`) and a sort order (`--sort-by=cpu`). Not every Pod in the namespace is part of the backend.

### Hint

`kubectl -n xa-13 top pod -l tier=backend --sort-by=cpu` puts the heaviest Pod on the first line. Write its name with `echo <name> > /opt/cka/xa-13/top-pod.txt`.

## Checks

- /opt/cka/xa-13/top-pod.txt holds the name of the backend Pod with the highest CPU usage

## Solution

```bash
k -n xa-13 top pod -l tier=backend --sort-by=cpu
# NAME      CPU(cores)   MEMORY(bytes)
# quotes    150m         1Mi
# billing   ...

echo quotes > /opt/cka/xa-13/top-pod.txt

# or in one go
k -n xa-13 top pod -l tier=backend --sort-by=cpu --no-headers | head -n 1 | awk '{print $1}' > /opt/cka/xa-13/top-pod.txt
cat /opt/cka/xa-13/top-pod.txt
```

Why it works: the kubelet on every node measures what each container uses, metrics-server collects those numbers and offers them through the metrics API, and `kubectl top` reads that API. `--sort-by=cpu` orders the list from highest to lowest. The label selector matters: Pod `render` uses more CPU than any backend Pod, but it is labelled `tier=frontend`, so it is not an answer to the question that was asked. The figures are sampled about every 15 seconds, so a freshly started Pod can take a minute to show up.
