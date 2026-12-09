---
id: ts-logs-01
title: Extract error lines from one container
domain: troubleshooting
competency: ts-logs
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

Pod `gateway` in namespace `ts-logs-01` runs two containers, `proxy` and `auth`.

Collect every log line of container `auth` that contains the string `ERROR` (upper case, exactly as written) and save those lines to `/opt/cka/ts-logs-01/auth-errors.log` on `cp1`.

The file must contain only those lines, unchanged and in the order they were logged. Lines from container `proxy` must not be in the file.

## Hints

### Hint

`kubectl logs <pod>` on a Pod with more than one container prints only one of them (the default container). Name the container you want.

### Hint

The flag is `-c <container>`. Look at the output first, then filter it.

### Hint

Pipe the logs through `grep ERROR` and redirect with `>`. Do not use `grep -i`: one `auth` line contains the lower-case word `errors` and is not an error.

## Checks

- File /opt/cka/ts-logs-01/auth-errors.log exists and is not empty
- The file contains no line from container proxy
- The file contains exactly the 4 ERROR lines of container auth, in log order

## Solution

```bash
k -n ts-logs-01 get pod gateway -o jsonpath='{.spec.containers[*].name}'; echo
k -n ts-logs-01 logs gateway -c auth | grep ERROR
k -n ts-logs-01 logs gateway -c auth | grep ERROR > /opt/cka/ts-logs-01/auth-errors.log

wc -l /opt/cka/ts-logs-01/auth-errors.log        # 4
```

Why it works: each container has its own log stream, made of whatever its process writes to stdout and stderr. `-c auth` selects the stream of that one container. `--all-containers` or the wrong container name would mix in the 5 `ERROR` lines that `proxy` logs. `grep` is case-sensitive by default, which is what the task asks for, and `>` writes the result to the file as the lab user, who owns the directory.
