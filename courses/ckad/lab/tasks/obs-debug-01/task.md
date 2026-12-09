---
id: obs-debug-01
title: A web server that restarts forever
domain: observability
competency: obs-debug
host: cp1
minutes: 6
difficulty: 1
kind: troubleshoot
snapshot: false
docs:
  - label: Debug Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/
  - label: Debug running Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/
  - label: Define a command and arguments for a container
    url: https://kubernetes.io/docs/tasks/inject-data-application/define-command-argument-container/
---

## Task

In namespace `obs-debug-01`, Deployment `docs` should run 2 Pods. Each Pod runs the small web server `httpd` from the image `busybox:1.36`, which is meant to serve the directory `/www` on port `8080`. The Pods never become ready and their restart count keeps growing.

Find the cause and fix the Deployment so that both Pods are ready and serve the page on port `8080`.

Keep the image, the container name `httpd`, the volume and the readiness probe as they are.

## Hints

### Hint

`kubectl -n obs-debug-01 get pods` shows the status and the restarts. A container that starts and exits again has something to say: read its log. If the current container has no output yet, add `--previous`.

### Hint

The log names one option that `httpd` does not know, followed by the list of options it does know. Compare that list with what the container is started with: `kubectl -n obs-debug-01 get deploy docs -o jsonpath='{.spec.template.spec.containers[0].args}'`.

### Hint

The port option of busybox `httpd` is a lower-case `-p`. Change `-P` to `-p` in `args` with `kubectl -n obs-debug-01 edit deployment docs` and wait for the rollout.

## Checks

- Deployment docs has 2 of 2 replicas updated and ready, still with image busybox:1.36
- A Pod of Deployment docs serves the page from /www on port 8080

## Solution

```bash
k -n obs-debug-01 get pods                           # CrashLoopBackOff, RESTARTS growing
k -n obs-debug-01 logs deploy/docs --previous        # httpd: invalid option ... then the usage text
k -n obs-debug-01 describe pod -l app=docs | grep -A6 'Last State'    # Terminated, Exit Code 1

k -n obs-debug-01 edit deployment docs               # args: -P  ->  -p
# or without an editor:
k -n obs-debug-01 patch deployment docs --type=json \
  -p '[{"op":"replace","path":"/spec/template/spec/containers/0/args/1","value":"-p"}]'

k -n obs-debug-01 rollout status deployment/docs
k -n obs-debug-01 exec deploy/docs -- wget -qO- http://127.0.0.1:8080/
```

Why it works: `CrashLoopBackOff` is not an error of its own. It means the container started, exited, and the kubelet is waiting longer and longer before each new try. The reason is whatever made the process exit, and a process that got as far as starting usually prints it. Here `httpd` rejected the option `-P`, printed its usage and exited with code 1. With `-p 8080` it stays in the foreground and listens, the readiness probe on port 8080 succeeds, and the Deployment replaces the crashing Pods. Fix the Deployment, not a Pod: Pods of a Deployment are thrown away and recreated from its template.
