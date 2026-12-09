---
id: xa-17
title: Autoscale a Deployment on CPU
domain: workloads
competency: work-autoscale
host: cp1
minutes: 6
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Horizontal Pod Autoscaling
    url: https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/
  - label: kubectl autoscale
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_autoscale/
---

## Task

Deployment `worker` in namespace `xa-17` runs a single replica and has a CPU request set.

Create a HorizontalPodAutoscaler named `worker` in namespace `xa-17` that:

- scales Deployment `worker`
- keeps between `2` and `6` replicas
- aims for an average CPU utilization of `60` percent
- waits `30` seconds (stabilization window) before it scales down

Do not change the replica count of the Deployment yourself.

## Hints

### Hint

`kubectl autoscale deployment <name>` creates the HPA without YAML. See `kubectl autoscale -h` for the flags that set minimum, maximum and the CPU target.

### Hint

The scale-down delay is not available as a flag. It is the field `spec.behavior.scaleDown.stabilizationWindowSeconds` of the HPA (`autoscaling/v2`). Add it with `kubectl -n xa-17 edit hpa worker` or with `kubectl patch`.

### Hint

`kubectl -n xa-17 get hpa worker` shows target, minimum, maximum and current replicas. Within about 15 seconds the HPA raises the Deployment to the minimum of 2 by itself.

## Checks

- HPA worker targets Deployment worker
- HPA worker has minReplicas 2 and maxReplicas 6
- The metric is CPU with an average utilization target of 60
- The scale-down stabilization window is 30 seconds
- The HPA has scaled Deployment worker to at least 2 replicas

## Solution

```bash
k -n xa-17 autoscale deployment worker --min=2 --max=6 --cpu=60%
# older kubectl releases do not know --cpu; there the flag is --cpu-percent=60

k -n xa-17 patch hpa worker --type=merge \
  -p '{"spec":{"behavior":{"scaleDown":{"stabilizationWindowSeconds":30}}}}'

k -n xa-17 get hpa worker
k -n xa-17 get deploy worker        # 2 replicas after a few seconds
```

The same as a manifest:

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: worker
  namespace: xa-17
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: worker
  minReplicas: 2
  maxReplicas: 6
  metrics:
    - type: Resource
      resource:
        name: cpu
        target:
          type: Utilization
          averageUtilization: 60
  behavior:
    scaleDown:
      stabilizationWindowSeconds: 30
```

Why it works: the HPA controller compares the measured CPU use of the Pods (from metrics-server) with their CPU request and changes `spec.replicas` of the target so that the average comes close to 60 percent, always staying between the minimum and the maximum. Utilization is a percentage of the request, which is why the Pods must have a CPU request. With one replica running and a minimum of 2, the controller scales up straight away. The stabilization window makes it use the highest recommendation of the last 30 seconds before removing Pods (the default is 300), which avoids flapping.
