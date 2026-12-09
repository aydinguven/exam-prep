---
id: env-resources-01
title: Make the Pods of a Deployment Guaranteed
domain: environment
competency: env-resources
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Resource management for Pods and containers
    url: https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/
  - label: Pod quality of service classes
    url: https://kubernetes.io/docs/concepts/workloads/pods/pod-qos/
  - label: kubectl set resources
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_set/kubectl_set_resources/
---

## Task

Deployment `invoice-api` in namespace `env-resources-01` runs 2 replicas. Its Pods have two containers, `api` and `log-agent`, and are currently in the QoS class `Burstable`.

1. Give container `api` the requests `cpu: 250m` and `memory: 128Mi` and the limits `cpu: 250m` and `memory: 128Mi`. Write the values in exactly this form.
2. Do not change container `log-agent`. It must keep its requests and limits of `cpu: 50m` and `memory: 32Mi`.

When you finish, both replicas must be ready and their Pods must be in the QoS class `Guaranteed`.

## Hints

### Hint

Requests and limits are set per container, under `resources` in the Pod template. `kubectl -n env-resources-01 get pod <name> -o jsonpath='{.status.qosClass}'` shows the class of a Pod.

### Hint

`kubectl set resources deployment <name>` takes `--requests` and `--limits`, each a comma-separated list such as `cpu=250m,memory=128Mi`. Without `-c <container>` it changes every container of the Pod.

### Hint

A Pod is `Guaranteed` only when every one of its containers has a CPU and a memory limit and each request equals its limit. `log-agent` already does; `api` has nothing, which is what keeps the Pods `Burstable`.

## Checks

- Container api requests cpu 250m and memory 128Mi
- Container api has the limits cpu 250m and memory 128Mi
- Both Pods of Deployment invoice-api are ready and in QoS class Guaranteed, and container log-agent still has cpu 50m and memory 32Mi

## Solution

```bash
k -n env-resources-01 get pods -o custom-columns=NAME:.metadata.name,QOS:.status.qosClass   # Burstable

k -n env-resources-01 set resources deployment invoice-api -c api \
  --requests=cpu=250m,memory=128Mi --limits=cpu=250m,memory=128Mi
k -n env-resources-01 rollout status deployment/invoice-api
k -n env-resources-01 get pods -o custom-columns=NAME:.metadata.name,QOS:.status.qosClass   # Guaranteed
```

Why it works: Kubernetes derives the QoS class from the requests and limits of all containers in the Pod. `Guaranteed` needs a CPU and a memory limit on every container with requests equal to the limits; `log-agent` already met that, and `api`, with no resources at all, made the Pods `Burstable`. `-c api` limits the change to that one container, so `log-agent` keeps its 50m and 32Mi. Because the resources are part of the Pod template, the change starts a rollout and the new Pods get the new class; the class of a Pod is fixed when it is created and is never set by hand.
