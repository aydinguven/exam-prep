---
id: work-selfheal-01
title: Add readiness and liveness probes
domain: workloads
competency: work-selfheal
host: cp1
minutes: 8
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Configure liveness, readiness and startup probes
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/
---

## Task

In namespace `work-selfheal-01` the Deployment `web` runs 2 replicas of `nginx:1.27` without any health checks.

Add two probes to its container:

1. A readiness probe that sends an HTTP GET to path `/` on port `80`, first after `5` seconds, then every `10` seconds.
2. A liveness probe that opens a TCP connection to port `80`, first after `15` seconds, then every `20` seconds.

When you finish, both replicas must be ready with the new settings.

## Hints

### Hint

Probes are fields of the container, next to `image`: `readinessProbe` and `livenessProbe`. There is no imperative command for them, so use `kubectl -n work-selfheal-01 edit deployment web`.

### Hint

Each probe has one check type (`httpGet`, `tcpSocket`, `exec` or `grpc`) plus timing fields. "First after" is `initialDelaySeconds`, "every" is `periodSeconds`.

### Hint

Search the docs page for `httpGet` and `tcpSocket` and copy the blocks. Indent them under the container, at the same level as `image:`.

## Checks

- Readiness probe is an HTTP GET on path / and port 80
- Readiness probe has initialDelaySeconds 5 and periodSeconds 10
- Liveness probe is a TCP check on port 80
- Liveness probe has initialDelaySeconds 15 and periodSeconds 20
- Deployment web has 2 updated and ready replicas

## Solution

```bash
k -n work-selfheal-01 edit deployment web
```

Add the two probes to the container:

```yaml
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        readinessProbe:
          httpGet:
            path: /
            port: 80
          initialDelaySeconds: 5
          periodSeconds: 10
        livenessProbe:
          tcpSocket:
            port: 80
          initialDelaySeconds: 15
          periodSeconds: 20
```

```bash
k -n work-selfheal-01 rollout status deployment/web
k -n work-selfheal-01 describe deployment web | grep -E 'Liveness|Readiness'
```

Why it works: the kubelet on each node runs the probes against the container. While the readiness probe fails, the Pod is taken out of Service endpoints but left alone, so it receives no traffic. When the liveness probe fails `failureThreshold` times in a row (3 by default), the kubelet restarts the container. Changing the probes changes the Pod template, so the Deployment rolls out new Pods; a new Pod only counts as ready once its readiness probe has passed.
