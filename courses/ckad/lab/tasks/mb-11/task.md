---
id: mb-11
title: Pods that never become ready
domain: observability
competency: obs-probes
host: cp1
minutes: 6
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Configure Liveness, Readiness and Startup Probes
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/
  - label: Liveness, Readiness, and Startup Probes
    url: https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/
---

## Task

In namespace `mb-11`, the 2 Pods of Deployment `courier-portal` run, but never become ready.

1. Find the cause and fix the readiness probe of container `portal`. Do not remove the probe, and keep its type, path, `periodSeconds` and `failureThreshold`.
2. Add a startup probe to container `portal` that opens a TCP connection to port `80` every `4` seconds and allows `30` failures before the container is restarted.

When you finish, both replicas must be ready.

## Hints

### Hint

`kubectl -n mb-11 describe pod -l app=courier-portal` shows the failing probe in the events at the bottom. Compare what it tries to reach with what the container declares and what nginx actually does.

### Hint

The probe asks a port nothing listens on. nginx in this image listens on the port given under `ports` in the container spec. Change only `readinessProbe.httpGet.port`, for example with `kubectl -n mb-11 edit deployment courier-portal`.

### Hint

A startup probe sits next to `readinessProbe` in the container: `startupProbe` with `tcpSocket.port`, `periodSeconds` and `failureThreshold`. Watch the result with `kubectl -n mb-11 rollout status deployment/courier-portal`.

## Checks

- The readiness probe of container portal is an HTTP GET on path / and port 80, still with periodSeconds 5 and failureThreshold 3
- Container portal has a startup probe that opens a TCP connection to port 80 with periodSeconds 4 and failureThreshold 30
- Deployment courier-portal is rolled out with 2 updated and ready replicas

## Solution

```bash
k -n mb-11 get pods                                   # 0/1 Running
k -n mb-11 describe pod -l app=courier-portal | tail -n 5
# Readiness probe failed: Get "http://10.244.x.y:8080/": dial tcp 10.244.x.y:8080: connect: connection refused
k -n mb-11 get deployment courier-portal -o yaml | grep -A8 ports:   # containerPort: 80

k -n mb-11 edit deployment courier-portal
```

In the editor, make container `portal` look like this:

```yaml
      - name: portal
        image: nginx:1.27
        ports:
        - containerPort: 80
        readinessProbe:
          httpGet:
            path: /
            port: 80
          periodSeconds: 5
          failureThreshold: 3
        startupProbe:
          tcpSocket:
            port: 80
          periodSeconds: 4
          failureThreshold: 30
```

```bash
k -n mb-11 rollout status deployment/courier-portal
k -n mb-11 get pods                                   # 1/1 Running
```

Why it works: a readiness probe that fails keeps the Pod out of the Ready state and out of every Service's endpoints, but never restarts the container, so the Pods look `Running` with `0/1` ready. The probe asked port 8080, where nothing listens, and every attempt was refused; nginx listens on 80. A startup probe runs first and holds back the readiness and liveness probes until it succeeds once. Here it allows 30 failures 4 seconds apart, so the application gets up to 120 seconds to start before the kubelet restarts the container. Both changes are in the Pod template, so the Deployment replaces the Pods with new ones that pass the probe.
