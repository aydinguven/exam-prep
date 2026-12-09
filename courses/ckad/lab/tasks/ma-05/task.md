---
id: ma-05
title: Readiness and liveness probes for a Deployment
domain: observability
competency: obs-probes
host: cp1
minutes: 6
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Configure liveness, readiness and startup probes
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/
  - label: Pod lifecycle, container probes
    url: https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/#container-probes
---

## Task

In namespace `ma-05`, Deployment `reviews` runs 2 replicas with one container named `web` that listens on port `80`. The application answers `GET /ready` with status 200 when it can serve requests. The container has no health checks.

Add to container `web`:

- a readiness probe: HTTP GET on path `/ready`, port `80`, checked every `5` seconds
- a liveness probe: TCP connection to port `80`, first check `15` seconds after the container has started

Leave every other probe setting at its default. Both replicas must be ready afterwards.

## Hints

### Hint

Probes are fields of the container: `readinessProbe` and `livenessProbe`. `kubectl explain deployment.spec.template.spec.containers.readinessProbe` lists the probe types and the timing fields.

### Hint

An HTTP probe is `httpGet` with `path` and `port`, a TCP probe is `tcpSocket` with `port`. The interval is `periodSeconds`, the wait before the first check is `initialDelaySeconds`.

### Hint

Open the Deployment with `kubectl -n ma-05 edit deployment reviews` and add both blocks under the container `web`, on the same level as `image`. Then run `kubectl -n ma-05 rollout status deployment/reviews`.

## Checks

- Container web has a readiness probe with HTTP GET /ready on port 80
- The readiness probe runs every 5 seconds
- Container web has a liveness probe with a TCP check on port 80 and an initial delay of 15 seconds
- Both replicas are updated and ready with the probes in place

## Solution

```bash
k -n ma-05 edit deployment reviews
```

Add to container `web`:

```yaml
        readinessProbe:
          httpGet:
            path: /ready
            port: 80
          periodSeconds: 5
        livenessProbe:
          tcpSocket:
            port: 80
          initialDelaySeconds: 15
```

```bash
k -n ma-05 rollout status deployment/reviews
k -n ma-05 describe deployment reviews | grep -E 'Liveness|Readiness'
k -n ma-05 get pods
```

Why it works: the kubelet runs both probes against each container. While the readiness probe fails, the Pod is not ready: it gets no traffic from Services and a rollout waits for it. When the liveness probe fails three times in a row (the default `failureThreshold`), the kubelet restarts the container. `periodSeconds` is the time between two checks and `initialDelaySeconds` delays the first one, which keeps a slow start from being taken for a hang. Adding probes changes the Pod template, so the Deployment replaces both Pods, and the new ones become ready only after `/ready` has answered.
