---
id: xb-05
title: One container of three will not start
domain: troubleshooting
competency: ts-logs
host: cp1
minutes: 8
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Debug running Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/
  - label: Secrets
    url: https://kubernetes.io/docs/concepts/configuration/secret/
  - label: kubectl logs
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_logs/
---

## Task

Deployment `report` in namespace `xb-05` runs one Pod with three containers. The Pod never becomes fully ready.

1. Find the container that does not start and write its name to `/opt/cka/xb-05/failed-container.txt`.
2. Fix the problem so that all three containers run. The Deployment manifest is correct and must not be changed. The value the application team expects for the missing setting is `s3cr3t-token`. Existing data must be kept.
3. From the logs of the container `worker`, save every line that contains `ERROR` to `/opt/cka/xb-05/worker-errors.log`. The file must contain no other lines.

## Hints

### Hint

`kubectl -n xb-05 get pods` shows `2/3` and a status that is not `Running`. `kubectl describe pod` lists the state of each container and, at the bottom, the events. The event message names exactly what could not be found.

### Hint

A container that takes an environment variable from a Secret key cannot be created while that key is missing: the status is `CreateContainerConfigError` and the container has no logs. Compare the keys in `kubectl -n xb-05 describe secret app-secret` with what the container asks for.

### Hint

Add the key without touching the others, for example with `kubectl patch secret app-secret -p '{"stringData":{"<KEY>":"<value>"}}'` or `kubectl edit secret` (values under `data` are base64, values under `stringData` are plain text). In a Pod with several containers, `kubectl logs` needs `-c <container>`.

## Checks

- All three containers of the report Pod are ready
- Secret app-secret has the key API_TOKEN with value s3cr3t-token and kept its other keys
- Container exporter runs and still reads API_TOKEN from the Secret
- File failed-container.txt names the container exporter
- File worker-errors.log holds the ERROR lines of container worker and nothing else

## Solution

```bash
k -n xb-05 get pods                                  # 2/3 CreateContainerConfigError
k -n xb-05 describe pod -l app=report | tail -5
# Error: couldn't find key API_TOKEN in Secret xb-05/app-secret   (container exporter)
echo exporter > /opt/cka/xb-05/failed-container.txt

k -n xb-05 describe secret app-secret                # only DB_PASSWORD and DB_USER
k -n xb-05 patch secret app-secret -p '{"stringData":{"API_TOKEN":"s3cr3t-token"}}'

k -n xb-05 get pods -w                               # 3/3 Running after a short while
k -n xb-05 logs deploy/report -c worker | grep ERROR > /opt/cka/xb-05/worker-errors.log
cat /opt/cka/xb-05/worker-errors.log
```

Why it works: the kubelet builds each container's environment before it starts the container. The container `exporter` asks for the key `API_TOKEN` of Secret `app-secret`, and that key did not exist, so the kubelet could not create the container (`CreateContainerConfigError`) while the other two ran normally. The kubelet keeps retrying, so once the key exists the container starts without recreating the Pod. `stringData` in the patch adds one key in plain text and leaves the other keys alone; recreating the Secret from scratch would have lost them. `kubectl logs` reads one container at a time, so `-c worker` selects the right stream and `grep` filters it before the redirect writes the file.
