---
id: obs-debug-03
title: Three replicas, none of them scheduled
domain: observability
competency: obs-debug
host: cp1
minutes: 7
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Debug Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/
  - label: Resource management for Pods and containers
    url: https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/
  - label: kubectl set resources
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_set/kubectl_set_resources/
---

## Task

In namespace `obs-debug-03`, Deployment `renderer` was rolled out with 3 replicas. Not one of its Pods has started.

The sizing agreed for the container `render` is a CPU request of `250m` and a memory request of `64Mi`.

Find out why the Pods do not start and fix it inside the Deployment, so that all 3 replicas are running and ready. Do not change the number of replicas or the image, and do not change any node.

## Hints

### Hint

`kubectl -n obs-debug-03 get pods -o wide` shows the status and an empty NODE column. A Pod without a node has not passed the scheduler yet, so there is no container and no log. The scheduler writes its reason as an event: `kubectl -n obs-debug-03 describe pod <pod>`.

### Hint

The `FailedScheduling` event counts the nodes and says for each group why it was ruled out. One group is the control plane with its taint, which is normal. Read what it says about the two workers, then compare it with `kubectl -n obs-debug-03 get deploy renderer -o jsonpath='{.spec.template.spec.containers[0].resources}'`.

### Hint

The container requests `25` CPUs, which means 25 whole cores, and no node has that many. Set the agreed value: `kubectl -n obs-debug-03 set resources deployment renderer -c render --requests=cpu=250m,memory=64Mi`.

## Checks

- Deployment renderer has 3 of 3 replicas updated and ready
- The namespace holds exactly 3 renderer Pods and all are Running
- Container render requests 250m CPU and 64Mi memory and still runs image nginx:1.27

## Solution

```bash
k -n obs-debug-03 get pods -o wide                          # Pending, no node
k -n obs-debug-03 describe pod -l app=renderer | grep -A3 Events
# FailedScheduling  0/3 nodes are available: ... Insufficient cpu ...
k -n obs-debug-03 get deploy renderer -o jsonpath='{.spec.template.spec.containers[0].resources}'
# {"requests":{"cpu":"25","memory":"64Mi"}}
k describe node w1 | grep -A6 Allocatable                   # a few CPUs at most

k -n obs-debug-03 set resources deployment renderer -c render --requests=cpu=250m,memory=64Mi
k -n obs-debug-03 rollout status deployment/renderer
k -n obs-debug-03 get pods -o wide
```

Why it works: `Pending` means the Pod exists in the API but no node has been chosen for it. The scheduler only places a Pod on a node whose free allocatable CPU and memory cover the Pod's requests. A request is a reservation, not a measurement, so a Pod that would use almost nothing is still refused if it asks for more than any node has. `cpu: "25"` is 25 cores; the intended quarter of a core is written `250m`. Changing the request changes the Pod template, so the Deployment creates new Pods that fit and removes the ones that never could. Labelling or resizing nodes is not something an application developer can do, and it would not have helped here.
