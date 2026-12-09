---
id: work-autoscale-01
title: Autoscale a Deployment on CPU
domain: workloads
competency: work-autoscale
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: HorizontalPodAutoscaler walkthrough
    url: https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale-walkthrough/
  - label: kubectl autoscale
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_autoscale/
---

## Task

In namespace `work-autoscale-01` the Deployment `web` runs 1 replica. Its container already has a CPU request.

Create a HorizontalPodAutoscaler named `web` for this Deployment that:

- keeps at least `2` and at most `6` replicas,
- aims for an average CPU utilization of `60` percent.

## Hints

### Hint

`kubectl autoscale deployment <name>` creates an HPA with the same name as the Deployment. Run `kubectl autoscale --help` and look at the examples.

### Hint

The flags are `--min`, `--max` and `--cpu`. A percentage of the CPU request is written with a percent sign: `--cpu=60%`.

### Hint

Check the result with `kubectl -n work-autoscale-01 get hpa web`. The TARGETS column shows `cpu: <unknown>/60%` for the first seconds and then a real number. The Deployment grows to 2 replicas within about 15 seconds because of the minimum.

## Checks

- HPA web targets Deployment web
- HPA web has minReplicas 2 and maxReplicas 6
- HPA web targets 60 percent average CPU utilization
- Deployment web has been scaled to at least 2 replicas

## Solution

```bash
k -n work-autoscale-01 autoscale deployment web --min=2 --max=6 --cpu=60%
k -n work-autoscale-01 get hpa web
k -n work-autoscale-01 get deploy web
```

The same object as YAML:

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: web
  namespace: work-autoscale-01
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: web
  minReplicas: 2
  maxReplicas: 6
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 60
```

Why it works: the HPA controller reads the Pods' CPU usage from metrics-server every 15 seconds and compares the average with the target, where utilization means usage divided by the container's CPU **request**. It then changes `spec.replicas` of the Deployment, always staying between `minReplicas` and `maxReplicas`. Because 1 replica is below the minimum, it scales to 2 at once. Without a CPU request on the container the HPA could not compute a percentage and TARGETS would stay `<unknown>`.
