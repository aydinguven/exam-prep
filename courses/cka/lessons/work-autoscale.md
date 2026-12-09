---
id: work-autoscale
title: Workload autoscaling
domain: workloads
competency: work-autoscale
order: 5
minutes: 15
---

## The idea

Autoscaling means Kubernetes changes the size of a workload by itself, based on measurements.

- The **HorizontalPodAutoscaler** (HPA) changes the **number of replicas** of a Deployment or StatefulSet. It is built in, and it is the one the exam asks for.
- **Vertical** scaling changes the CPU and memory **of each Pod** instead. Kubernetes can now resize a running Pod in place, and the optional VerticalPodAutoscaler add-on automates it.

The HPA is a control loop that runs every 15 seconds:

```text
desiredReplicas = ceil( currentReplicas x currentMetric / targetMetric )
```

With 2 replicas at 90% CPU and a target of 60%, it wants `ceil(2 x 90 / 60) = 3`. The result is always kept between `minReplicas` and `maxReplicas`.

Two things must be in place for a CPU or memory HPA:

1. **metrics-server** must run. It collects usage from the kubelets and serves it through the metrics API; `kubectl top pods` uses the same data. The lab has it in `kube-system`.
2. The containers must have a **request** for the measured resource. "Utilization 60%" means 60% of the request. Without a request the HPA shows `<unknown>` and does nothing.

## Create an HPA imperatively

```bash
kubectl autoscale deployment web --min=2 --max=6 --cpu=60%
kubectl get hpa                       # TARGETS shows current/target, e.g. cpu: 12%/60%
kubectl describe hpa web              # conditions and scaling events
```

`--cpu=60%` targets average utilization. A quantity instead of a percentage (`--cpu=200m`) targets an average absolute value per Pod. `--memory` works the same way. The HPA gets the name of the Deployment unless you pass `--name`. Older material uses `--cpu-percent=60`; current kubectl documents only `--cpu`.

Add `--dry-run=client -o yaml` to get the manifest when you need more than the flags offer.

## The manifest (autoscaling/v2)

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: web
spec:
  scaleTargetRef:                  # what to scale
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
        type: Utilization          # percent of the request
        averageUtilization: 60
  - type: Resource
    resource:
      name: memory
      target:
        type: AverageValue         # absolute amount per Pod
        averageValue: 200Mi
  behavior:
    scaleDown:
      stabilizationWindowSeconds: 120    # wait this long before shrinking (default 300)
      policies:
      - type: Pods
        value: 1                         # remove at most 1 Pod ...
        periodSeconds: 60                # ... per minute
    scaleUp:
      stabilizationWindowSeconds: 0      # grow immediately (default)
      policies:
      - type: Percent
        value: 100                       # at most double per 15 seconds
        periodSeconds: 15
```

With several metrics the HPA computes a replica count for each and uses the **highest**. `behavior` is optional and tunes the speed: the stabilization window makes the HPA use the highest recommendation of the last N seconds, so a short dip in load does not remove Pods at once. That is why scaling down takes 5 minutes by default.

`autoscaling/v2` is the only version to write. `autoscaling/v1` still exists but knows nothing except a CPU percentage.

## Reading an HPA

| What you see | Cause | Fix |
|---|---|---|
| TARGETS `cpu: <unknown>/60%` for more than a minute | No CPU request on the containers | `kubectl set resources deployment web --requests=cpu=100m` |
| `<unknown>`, and `kubectl top pods` also fails | metrics-server is not running or not ready | `kubectl -n kube-system get deploy metrics-server`, read its logs |
| `describe hpa`: `FailedGetScale` | `scaleTargetRef` names a workload that does not exist | Correct kind and name |
| Replicas do not drop after the load is gone | Scale-down stabilization window | Wait, or lower it in `behavior` |
| Replicas jump back after `kubectl scale` | The HPA owns `replicas` now | Change `minReplicas` / `maxReplicas` instead |

## Vertical scaling in short

**In-place Pod resize** is stable since v1.35. CPU and memory requests and limits of a running Pod can be changed through the Pod's `resize` subresource, in most cases without a restart:

```bash
kubectl patch pod web --subresource resize --patch \
  '{"spec":{"containers":[{"name":"nginx","resources":{"requests":{"cpu":"200m"},"limits":{"cpu":"400m"}}}]}}'
kubectl get pod web -o jsonpath='{.status.containerStatuses[0].resources}'
```

Only CPU and memory can be resized, and the Pod's QoS class cannot change. A container can state per resource whether a resize needs a restart, with `resizePolicy` (`NotRequired`, the default, or `RestartContainer`).

The **VerticalPodAutoscaler** (VPA) is a separate project with its own CRD (`autoscaling.k8s.io/v1`). It watches usage and recommends or applies new requests. It is not installed in the lab cluster, and you should not run it together with an HPA on the same CPU or memory metric. For the exam, know what it is.

## Exam traps

- Creating the HPA before checking that the Deployment has CPU requests. Look first: `kubectl get deploy web -o yaml | grep -A4 resources`.
- Forgetting the percent sign: `--cpu=60` means 60 millicores per Pod, not 60%.
- The HPA and the Deployment must be in the same namespace.
- Leaving `replicas` in a Deployment manifest you re-apply fights with the HPA. On the exam it does not matter; in real life remove it.
- TARGETS shows `<unknown>` for the first 15 to 60 seconds. That is normal; do not wait for it.

## Find it in the docs

- [HorizontalPodAutoscaler walkthrough](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale-walkthrough/)
- [Autoscaling workloads](https://kubernetes.io/docs/concepts/workloads/autoscaling/)
- [kubectl autoscale](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_autoscale/)
- [Resize CPU and memory resources assigned to containers](https://kubernetes.io/docs/tasks/configure-pod-container/resize-container-resources/)

## Try it

```bash
kubectl top nodes                                  # proves metrics-server works
kubectl create namespace try-hpa
kubectl -n try-hpa create deployment web --image=nginx:1.27
kubectl -n try-hpa set resources deployment web --requests=cpu=50m
kubectl -n try-hpa autoscale deployment web --min=2 --max=4 --cpu=50%
kubectl -n try-hpa get hpa web -o yaml | head -30  # the autoscaling/v2 object
kubectl -n try-hpa get hpa,deploy                  # after 30s: 2 replicas, TARGETS filled in
kubectl delete namespace try-hpa
```

Then do the tasks for this topic.
