---
id: ma-16
title: One container's log and the Pod that restarts most
domain: observability
competency: obs-logs
host: cp1
minutes: 5
difficulty: 2
kind: build
snapshot: false
docs:
  - label: kubectl logs
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_logs/
  - label: Logging architecture
    url: https://kubernetes.io/docs/concepts/cluster-administration/logging/
  - label: kubectl Quick Reference
    url: https://kubernetes.io/docs/reference/kubectl/quick-reference/
---

## Task

Work in namespace `ma-16`. Do not change or delete anything in it.

1. Pod `dispatch` runs the containers `web` and `tracker`. Save the complete log of container `tracker` to `/opt/ckad/ma-16/tracker.log`, exactly as the container wrote it, with nothing added.
2. Several Pods in the namespace carry the label `app=packer`. Find the one among them whose containers have restarted most often and write only its name, on one line, to `/opt/ckad/ma-16/most-restarts.txt`.

## Hints

### Hint

In a Pod with two containers, `kubectl logs` needs `-c <container>` to know which log you mean. The shell's `>` sends the output to a file.

### Hint

`kubectl get pods -l <label>` lists only the Pods with that label, and the `RESTARTS` column counts container restarts. Other Pods in the namespace may restart too: they are not part of the question.

### Hint

`kubectl -n ma-16 get pods -l app=packer --sort-by='.status.containerStatuses[0].restartCount'` puts the answer on the last line. Write it with `echo <name> > /opt/ckad/ma-16/most-restarts.txt`.

## Checks

- tracker.log contains the complete log of container tracker of Pod dispatch and nothing else
- most-restarts.txt holds only the name of the Pod labelled app=packer with the most restarts

## Solution

```bash
k -n ma-16 logs dispatch -c tracker > /opt/ckad/ma-16/tracker.log
wc -l /opt/ckad/ma-16/tracker.log                     # 10

k -n ma-16 get pods -l app=packer --sort-by='.status.containerStatuses[0].restartCount'
# packer-3 0, packer-1 1, packer-2 3: packer-2 is last
echo packer-2 > /opt/ckad/ma-16/most-restarts.txt
```

Why it works: each container has its own log, and `-c` picks it; without `-c`, `kubectl logs` falls back to the Pod's default container, which here is `web`. The redirection is done by your shell on `cp1`, so the file lands there. `-l app=packer` limits the list to the Pods the question is about: Pod `label-printer` restarts as well but carries another label. `--sort-by` takes a JSONPath into each Pod and sorts by it in ascending order, so the Pod with the highest `restartCount` comes last. The `RESTARTS` column of a plain `kubectl get pods` shows the same numbers if you prefer to read them.
