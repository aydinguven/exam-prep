---
id: obs-probes-03
title: Protect a slow starter with a startup probe
domain: observability
competency: obs-probes
host: cp1
minutes: 9
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Configure liveness, readiness and startup probes
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/
  - label: Liveness, readiness and startup probes (concept)
    url: https://kubernetes.io/docs/concepts/configuration/liveness-readiness-startup-probes/
---

## Task

On `cp1` the file `/opt/ckad/obs-probes-03/warehouse.yaml` describes a Pod named `warehouse` for namespace `obs-probes-03`. Its application needs about 30 seconds before it listens on port `8080`. The liveness probe in the manifest does not wait that long: created as it is, the container would be killed during every start.

Edit the manifest, then create the Pod from it:

1. Add a startup probe to container `api`: an HTTP GET on path `/ready`, port `8080`, every `5` seconds, with no initial delay. It must give the application exactly `90` seconds to start before the container is restarted.
2. Add a readiness probe to container `api` that runs the command `cat /www/ready` every `5` seconds.
3. Do not change the liveness probe, the image or the command.

When you finish, Pod `warehouse` must be ready and its container must never have restarted. If you created the Pod with a mistake, delete it and create it again.

## Hints

### Hint

A startup probe is written like any other probe, under the container, with the key `startupProbe`. While it has not succeeded yet, the kubelet runs neither the liveness nor the readiness probe.

### Hint

No field holds "90 seconds". The time a startup probe allows is `failureThreshold` times `periodSeconds`. With a probe every 5 seconds, how many failures add up to 90 seconds?

### Hint

`failureThreshold: 18` with `periodSeconds: 5`. The readiness probe uses `exec` with `command: ["cat", "/www/ready"]`. Create the Pod with `kubectl apply -f /opt/ckad/obs-probes-03/warehouse.yaml` and watch it with `kubectl -n obs-probes-03 get pod warehouse -w`: it turns `1/1` after a bit more than 30 seconds.

## Checks

- Startup probe of container api is an HTTP GET on path /ready and port 8080
- The startup probe allows exactly 90 seconds (periodSeconds 5, failureThreshold 18, no initial delay)
- Readiness probe of container api runs cat /www/ready every 5 seconds
- The command and the liveness probe of container api are unchanged
- Pod warehouse is ready and its container has never restarted

## Solution

```bash
cd /opt/ckad/obs-probes-03
vim warehouse.yaml
```

Add both probes to the container, next to the `livenessProbe` that is already there:

```yaml
    startupProbe:
      httpGet:
        path: /ready
        port: 8080
      periodSeconds: 5
      failureThreshold: 18
    readinessProbe:
      exec:
        command: ["cat", "/www/ready"]
      periodSeconds: 5
```

```bash
k apply -f warehouse.yaml
k -n obs-probes-03 get pod warehouse -w        # 0/1 for about 35 seconds, then 1/1, RESTARTS 0
k -n obs-probes-03 describe pod warehouse | grep -E 'Liveness|Readiness|Startup'
```

Why it works: until a startup probe has succeeded once, the kubelet holds the liveness and readiness probes back. The startup probe may fail `failureThreshold` times before the container is restarted, so the application gets 18 x 5 = 90 seconds. It answers on `/ready` after about 30 seconds, the startup probe succeeds and never runs again, and from then on the strict liveness probe (2 failures, 5 seconds apart) guards the running application. The readiness probe runs `cat` inside the container: exit code 0 means ready. A long `initialDelaySeconds` on the liveness probe would also get the Pod through its start, but it is a fixed guess: too short and the container is killed anyway, too long and a hang right after the start goes unnoticed.
