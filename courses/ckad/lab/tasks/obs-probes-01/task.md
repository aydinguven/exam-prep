---
id: obs-probes-01
title: Give a Deployment its health checks
domain: observability
competency: obs-probes
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Configure liveness, readiness and startup probes
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/
  - label: Liveness, readiness and startup probes (concept)
    url: https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/
---

## Task

In namespace `obs-probes-01` the Deployment `storefront` runs 3 replicas of `nginx:1.27` in a container named `web`. It has no health checks.

Add two probes to container `web`:

1. A readiness probe that sends an HTTP GET to path `/index.html` on port `80`. The first probe runs after `3` seconds, then one every `5` seconds. The Pod counts as not ready after `2` failed probes in a row.
2. A liveness probe that opens a TCP connection to port `80`. The first probe runs after `10` seconds, then one every `15` seconds. Each attempt may take at most `2` seconds.

When you finish, all 3 replicas must run with both probes and be ready.

## Hints

### Hint

There is no imperative command that adds a probe. Open the Deployment with `kubectl -n obs-probes-01 edit deployment storefront` and add the probes to the container, at the same level as `image`.

### Hint

`kubectl explain deployment.spec.template.spec.containers.readinessProbe` lists the fields. The kind of check is one of `httpGet`, `tcpSocket`, `exec` or `grpc`. The timing fields sit next to it, not inside it.

### Hint

"First after N seconds" is `initialDelaySeconds`, "every N seconds" is `periodSeconds`, "N failed probes in a row" is `failureThreshold`, "at most N seconds per attempt" is `timeoutSeconds`. After saving, `kubectl -n obs-probes-01 rollout status deployment/storefront` waits for the new Pods.

## Checks

- Readiness probe of container web is an HTTP GET on path /index.html and port 80
- Readiness probe has initialDelaySeconds 3, periodSeconds 5 and failureThreshold 2
- Liveness probe of container web is a TCP check on port 80
- Liveness probe has initialDelaySeconds 10, periodSeconds 15 and timeoutSeconds 2
- All 3 replicas run with both probes and are ready

## Solution

```bash
k -n obs-probes-01 edit deployment storefront
```

Add the two probes under the container:

```yaml
      containers:
      - name: web
        image: nginx:1.27
        readinessProbe:
          httpGet:
            path: /index.html
            port: 80
          initialDelaySeconds: 3
          periodSeconds: 5
          failureThreshold: 2
        livenessProbe:
          tcpSocket:
            port: 80
          initialDelaySeconds: 10
          periodSeconds: 15
          timeoutSeconds: 2
```

```bash
k -n obs-probes-01 rollout status deployment/storefront
k -n obs-probes-01 get pods
k -n obs-probes-01 describe deployment storefront | grep -E 'Liveness|Readiness'
```

Why it works: probes are part of the container definition in the Pod template, so saving the edit starts a rolling update and every new Pod is created with them. The kubelet on each node then runs the checks itself: an HTTP status from 200 to 399 on `/index.html` marks the Pod ready, and a TCP connection that opens on port 80 keeps the container from being restarted. The readiness probe also slows the rollout down in a useful way: an old Pod is only removed after a new one has passed its first readiness check.
