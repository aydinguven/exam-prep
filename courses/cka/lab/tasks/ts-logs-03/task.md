---
id: ts-logs-03
title: Pods stuck before they ever start
domain: troubleshooting
competency: ts-logs
host: cp1
minutes: 6
difficulty: 1
kind: troubleshoot
snapshot: false
docs:
  - label: Debug Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/
  - label: Images
    url: https://kubernetes.io/docs/concepts/containers/images/
---

## Task

Deployment `web` in namespace `ts-logs-03` was created to run the official `nginx` image, version `1.27`, with 3 replicas. None of its Pods has ever become ready.

1. Find out why the containers do not start. Write the image reference that the node failed to pull, exactly as the Deployment specifies it, to `/opt/cka/ts-logs-03/failed-image.txt` on `cp1`.
2. Fix the Deployment so that all 3 replicas run `nginx:1.27`.

## Hints

### Hint

A container that has never started has no logs, so `kubectl logs` cannot help. What the cluster tried and what went wrong is recorded as events. `kubectl describe pod <name>` prints them at the bottom.

### Hint

`ErrImagePull` and `ImagePullBackOff` mean the kubelet could not download the image. The event message quotes the image name it tried. Read it character by character and compare it with what the task says should run.

### Hint

`kubectl set image deployment/web <container>=nginx:1.27` fixes it without an editor. The container name is in `kubectl describe` (for a Deployment made with `kubectl create deployment` it is the image name without the tag).

## Checks

- File /opt/cka/ts-logs-03/failed-image.txt names the image that could not be pulled
- Deployment web runs image nginx:1.27
- Deployment web has 3 ready replicas
- No Pod of Deployment web is left waiting on an image pull

## Solution

```bash
k -n ts-logs-03 get pods                              # ImagePullBackOff or ErrImagePull, 0/1
k -n ts-logs-03 describe pod -l app=web | grep -A12 Events
k -n ts-logs-03 get events --sort-by=.lastTimestamp   # Failed to pull image "nginx:1.277": ... not found

echo nginx:1.277 > /opt/cka/ts-logs-03/failed-image.txt

k -n ts-logs-03 set image deployment/web nginx=nginx:1.27
k -n ts-logs-03 rollout status deployment web
k -n ts-logs-03 get pods
```

Why it works: before a container can run, the kubelet asks containerd to pull its image. The registry has no tag `1.277` for `nginx`, so the pull fails (`ErrImagePull`) and the kubelet retries with growing pauses (`ImagePullBackOff`). No container exists yet, so there is nothing for `kubectl logs` to show; the evidence is in the Pod's events. Changing the image in the Pod template starts a rollout, and the new Pods pull the existing tag `1.27`.
