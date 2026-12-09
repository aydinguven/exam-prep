---
id: obs-monitor-02
title: Report on the state of a namespace
domain: observability
competency: obs-monitor
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: kubectl quick reference
    url: https://kubernetes.io/docs/reference/kubectl/quick-reference/
  - label: JSONPath support
    url: https://kubernetes.io/docs/reference/kubectl/jsonpath/
  - label: Pod quality of service classes
    url: https://kubernetes.io/docs/concepts/workloads/pods/pod-qos/
  - label: kubectl events
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_events/
---

## Task

Namespace `obs-monitor-02` holds five Pods: `billing`, `exporter`, `notifier`, `pricing` and `sync-worker`. Answer four questions about them. Do not change or delete anything in the namespace.

Write each answer, and nothing else, on one line of its own file in `/opt/ckad/obs-monitor-02/`:

1. `restarts.txt`: the name of the Pod whose container has been restarted most often.
2. `qos.txt`: the quality of service (QoS) class of Pod `billing`, spelled exactly as Kubernetes reports it.
3. `node.txt`: the name of the node that Pod `pricing` runs on.
4. `warning.txt`: the reason (the word in the REASON column) of the most recent event of type `Warning` that belongs to Pod `exporter`.

## Hints

### Hint

`kubectl -n obs-monitor-02 get pods -o wide` answers two of the questions at a glance: it has a RESTARTS column and a NODE column.

### Hint

The QoS class is not in any column. Kubernetes computes it from the requests and limits of all containers and stores it in the Pod's status: look near the end of `kubectl -n obs-monitor-02 describe pod billing`, or read the field `.status.qosClass`.

### Hint

Events are objects of their own. `kubectl -n obs-monitor-02 events --for pod/exporter --types=Warning` lists the warnings of one Pod in time order, newest last. The REASON column holds the word you need.

## Checks

- restarts.txt contains only the name of the Pod with the most restarts
- qos.txt contains the QoS class of Pod billing
- node.txt contains the name of the node Pod pricing runs on
- warning.txt contains the reason of the most recent Warning event of Pod exporter

## Solution

```bash
cd /opt/ckad/obs-monitor-02
k -n obs-monitor-02 get pods -o wide                 # RESTARTS and NODE columns

echo sync-worker > restarts.txt
k -n obs-monitor-02 get pod billing -o jsonpath='{.status.qosClass}' > qos.txt
k -n obs-monitor-02 get pod pricing -o jsonpath='{.spec.nodeName}' > node.txt

k -n obs-monitor-02 events --for pod/exporter --types=Warning
echo FailedMount > warning.txt
cat restarts.txt qos.txt node.txt warning.txt
```

The answers are `sync-worker`, `Burstable`, the node shown for `pricing` (it differs from cluster to cluster) and `FailedMount`.

Why it works: everything asked here is already recorded by the cluster, so no tool beyond `kubectl` is needed. The kubelet counts container restarts in `.status.containerStatuses[].restartCount`, which `kubectl get pods` shows as RESTARTS: `sync-worker` failed three times before it stayed up, `notifier` once. The QoS class is derived from the resources of all containers: `billing` has one container with equal requests and limits and one with requests only, so it is not `Guaranteed`, and because something is requested it is not `BestEffort` either. The scheduler writes its decision to `.spec.nodeName`. Pod `exporter` never starts because it mounts a ConfigMap that does not exist, and the kubelet reports every failed attempt as a `Warning` event with the reason `FailedMount`.
