---
id: obs-probes-02
title: Healthy application, endless restarts
domain: observability
competency: obs-probes
host: cp1
minutes: 7
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Configure liveness, readiness and startup probes
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/
  - label: Debug running Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-running-pod/
---

## Task

In namespace `obs-probes-02` the Deployment `inventory` runs 2 Pods. The application in them starts fine and answers requests, yet the container of every Pod is restarted again and again.

Find the cause and fix the Deployment so that its Pods stay up.

Rules:

- The health checks must stay. Do not remove a probe and do not change any timing value of a probe.
- Do not change the image or the command of the container.

When you finish, both Pods must be ready and must not restart any more.

## Hints

### Hint

`kubectl -n obs-probes-02 get pods` shows the RESTARTS column growing. A container that is restarted without exiting by itself is being killed by something. `kubectl -n obs-probes-02 describe pod <name>` tells you by what: read the Events at the bottom.

### Hint

The events say `Liveness probe failed` with `connection refused`. The readiness probe of the same container does not fail. Compare the two probes in `kubectl -n obs-probes-02 get deployment inventory -o yaml`, and compare them with the port the application listens on (see the container's command and `containerPort`).

### Hint

The liveness probe asks port `8008`, where nothing listens. The application listens on `8080`. Change only that number, with `kubectl -n obs-probes-02 edit deployment inventory`, and wait for the rollout.

## Checks

- The liveness probe is still an HTTP GET on path /healthz and now uses port 8080
- The corrected liveness probe kept its timing values and the readiness probe is unchanged
- Both replicas run with the corrected probe and are ready
- The Pods with the corrected probe stay ready for 20 seconds without a restart

## Solution

```bash
k -n obs-probes-02 get pods                               # RESTARTS keeps growing
k -n obs-probes-02 get events --field-selector reason=Unhealthy
# Liveness probe failed: Get "http://10.244.x.x:8008/healthz": ... connect: connection refused
k -n obs-probes-02 get deployment inventory -o yaml | grep -B2 -A8 Probe

k -n obs-probes-02 patch deployment inventory --type=json \
  -p '[{"op":"replace","path":"/spec/template/spec/containers/0/livenessProbe/httpGet/port","value":8080}]'

k -n obs-probes-02 rollout status deployment/inventory
k -n obs-probes-02 get pods                               # 1/1, RESTARTS 0 and staying there
```

`kubectl -n obs-probes-02 edit deployment inventory` and changing `port: 8008` to `port: 8080` under `livenessProbe` does the same.

Why it works: a liveness probe that fails `failureThreshold` times in a row makes the kubelet kill the container and start it again, no matter how healthy the application is. Here the probe connected to port 8008, where nothing listens, so every attempt was refused and each container lived for about ten seconds. The readiness probe pointed at the right port, which is why the Pods even became ready between two restarts. The fix is to correct the probe, not to delete it: with port 8080 the kubelet reaches `/healthz`, gets a 200 and leaves the container alone. Because the probe is part of the Pod template, the change rolls out new Pods, and their restart count starts at 0.
