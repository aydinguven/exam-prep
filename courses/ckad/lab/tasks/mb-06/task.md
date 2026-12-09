---
id: mb-06
title: A Deployment that gets no Pods
domain: environment
competency: env-resources
host: cp1
minutes: 7
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Limit Ranges
    url: https://kubernetes.io/docs/concepts/policy/limit-range/
  - label: Resource management for Pods and containers
    url: https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/
---

## Task

In namespace `mb-06`, Deployment `fleet-telemetry` should run 2 replicas but has no Pods at all.

Find the cause and change the Deployment so that both replicas run. For its container `telemetry`:

- leave the CPU request and the CPU limit as they are
- set the memory request to the smallest value the namespace allows
- set the memory limit to the largest value the namespace allows

Write the memory values in `Mi`. Do not change or delete any other object in the namespace.

## Hints

### Hint

There are no Pods to describe, so look one level up. The Deployment creates a ReplicaSet, and the ReplicaSet creates the Pods: `kubectl -n mb-06 describe replicaset` shows in its events why creating them fails.

### Hint

The event names a minimum that the container's request does not reach. Such per-container minimums and maximums come from a LimitRange: `kubectl -n mb-06 describe limitrange` prints them as a table.

### Hint

`kubectl -n mb-06 set resources deployment fleet-telemetry -c telemetry --requests=memory=<min> --limits=memory=<max>` changes only the values you name and keeps the CPU values. Fill in the Min and Max memory from the LimitRange.

## Checks

- Container telemetry requests 100m CPU and 64Mi memory
- Container telemetry is limited to 200m CPU and 256Mi memory
- Deployment fleet-telemetry has 2 ready replicas and LimitRange fleet-limits still has its original minimum and maximum

## Solution

```bash
k -n mb-06 get deployment,replicaset,pods
k -n mb-06 describe replicaset | tail -n 5
# Error creating: pods "fleet-telemetry-..." is forbidden: minimum memory usage per Container is 64Mi, but request is 32Mi
k -n mb-06 describe limitrange fleet-limits
# Container  memory  min 64Mi  max 256Mi

k -n mb-06 set resources deployment fleet-telemetry -c telemetry \
  --requests=memory=64Mi --limits=memory=256Mi
k -n mb-06 rollout status deployment/fleet-telemetry
```

Why it works: a LimitRange is checked by an admission plugin each time a Pod is created. A container whose request is below `min`, or whose limit is above `max`, makes the API server reject the whole Pod. The Deployment and the ReplicaSet are accepted, because the rule applies to Pods only, so the failure is visible only in the events of the ReplicaSet. The bounds are inclusive: a request of exactly 64Mi and a limit of exactly 256Mi are allowed. Changing the Pod template creates a new ReplicaSet whose Pods pass admission.
