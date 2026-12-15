---
id: obs-probes-04
title: Start-up and shutdown hooks for a web server
domain: observability
competency: obs-probes
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Attach handlers to container lifecycle events
    url: https://kubernetes.io/docs/tasks/configure-pod-container/attach-handler-lifecycle-event/
  - label: Container lifecycle hooks
    url: https://kubernetes.io/docs/concepts/containers/container-lifecycle-hooks/
---

## Task

In namespace `obs-probes-04` the Deployment `web` runs nginx. Clients lose requests when its Pods are replaced, because nginx is stopped the moment a Pod is deleted.

Change the Deployment `web` so that for its container `nginx`:

1. Right after the container is created, a hook writes the text `started` into the file `/usr/share/nginx/html/ready.txt`.
2. Before the container is stopped, a hook waits `5` seconds, so that requests on their way can finish.
3. A Pod gets `45` seconds in total to shut down before it is killed.

Do not change the image or the number of replicas.

## Hints

### Hint

Things that run once at the start or at the end of a container are lifecycle hooks, not probes. They go under `lifecycle` in the container: `postStart` and `preStop`.

### Hint

Each hook has one handler. `exec` runs a command in the container and is not run by a shell, so redirection needs `sh -c`. The wait before stopping can be an `exec` handler that runs `sleep 5`, or a `sleep` handler with `seconds: 5`.

### Hint

The shutdown time is `terminationGracePeriodSeconds`. It belongs to the Pod, so in a Deployment it sits under `spec.template.spec`, next to `containers`, not inside the container. Use `kubectl -n obs-probes-04 edit deployment web`.

## Checks

- Deployment web still has 1 ready replica with image nginx:1.27
- The container nginx has a postStart hook
- The container nginx has a preStop hook that waits 5 seconds
- The Pod template sets terminationGracePeriodSeconds to 45
- In the running Pod the file /usr/share/nginx/html/ready.txt contains started

## Solution

```bash
k -n obs-probes-04 edit deployment web
```

The Pod template after the change:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: obs-probes-04
  labels:
    app: web
spec:
  replicas: 1
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      terminationGracePeriodSeconds: 45
      containers:
      - name: nginx
        image: nginx:1.27
        lifecycle:
          postStart:
            exec:
              command: ["sh", "-c", "echo started > /usr/share/nginx/html/ready.txt"]
          preStop:
            exec:
              command: ["sh", "-c", "sleep 5"]
```

```bash
k -n obs-probes-04 rollout status deployment/web
k -n obs-probes-04 exec deploy/web -- cat /usr/share/nginx/html/ready.txt
```

Why it works: `postStart` runs once, right after the container is created, so every new Pod writes the file. When a Pod is deleted, the kubelet first runs `preStop` to its end and only then sends the TERM signal to nginx. During those 5 seconds the Pod is already out of the Service, and requests that were on their way still get an answer. `terminationGracePeriodSeconds` is the limit for the hook and the shutdown together. It is a field of the Pod, which is why it sits next to `containers`.
