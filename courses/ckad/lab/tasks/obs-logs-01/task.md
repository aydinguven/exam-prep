---
id: obs-logs-01
title: Save the right container's log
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
  - label: Logging architecture
    url: https://kubernetes.io/docs/concepts/cluster-administration/logging/
---

## Task

Pod `checkout` in namespace `obs-logs-01` runs two containers, `web` and `payments`. Each has written some log lines.

1. Save the complete log of container `web` to `/opt/ckad/obs-logs-01/web.log`.
2. Save every log line of container `payments` that contains the word `DECLINED`, written in capitals like that, to `/opt/ckad/obs-logs-01/declined.log`.

Both files must hold the lines exactly as the containers wrote them, in the same order, with nothing added. Lines of container `web` do not belong in `declined.log`.

## Hints

### Hint

In a Pod with more than one container, `kubectl logs` wants to know which container you mean. The option for that is `-c <container>`.

### Hint

`kubectl logs` prints to your terminal like any other command, so the shell can send the output to a file with `>` or through a filter with `|` first.

### Hint

`kubectl -n obs-logs-01 logs checkout -c payments | grep DECLINED` keeps the matching lines. `grep` tells capitals and small letters apart unless you add `-i`, and here you must not: one line contains `declined` in small letters and is not wanted.

## Checks

- web.log contains the complete log of container web, 12 lines, and nothing else
- declined.log contains no line of container web
- declined.log contains exactly the 3 DECLINED lines of container payments, in log order

## Solution

```bash
k -n obs-logs-01 logs checkout                    # only the default container: check which one you got
k -n obs-logs-01 logs checkout -c web > /opt/ckad/obs-logs-01/web.log
k -n obs-logs-01 logs checkout -c payments | grep DECLINED > /opt/ckad/obs-logs-01/declined.log

wc -l /opt/ckad/obs-logs-01/*.log                 # 12 and 3
```

Why it works: every container has its own log, which is what its process wrote to stdout and stderr. `-c` picks the container; without it `kubectl logs` takes the default container of the Pod, which is the first one unless an annotation says otherwise, and tells you so. `--all-containers` would mix both logs, and container `web` also wrote lines with `DECLINED` in them, so filtering the mixed output gives the wrong answer. The redirection `>` is done by your shell on `cp1`, which is why the file ends up there and not in the Pod.
