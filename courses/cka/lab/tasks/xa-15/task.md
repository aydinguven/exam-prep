---
id: xa-15
title: Pods that never get a node
domain: troubleshooting
competency: ts-components
host: cp1
minutes: 6
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Assigning Pods to Nodes
    url: https://kubernetes.io/docs/concepts/scheduling-eviction/assign-pod-node/
  - label: Debug Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/
---

## Task

Deployment `cache` in namespace `xa-15` has been created, but none of its 3 Pods has started.

The Pods are meant to run on the node that was prepared for this application. That node is marked with a label whose key is `xa-15/disk`.

Find out why the Pods do not start and fix the Deployment so that all 3 replicas are ready on that node.

Do not add, change or remove any node label, and keep using a `nodeSelector` with the key `xa-15/disk`.

## Hints

### Hint

A Pod in `Pending` with no node has not been scheduled. The scheduler explains itself in the events: `kubectl -n xa-15 describe pod <pod>` and read the last lines.

### Hint

"didn't match Pod's node affinity/selector" means no node has the labels the Pod asks for. See what the Pod asks for with `kubectl -n xa-15 get deploy cache -o yaml | grep -A2 nodeSelector`, and what the nodes offer with `kubectl get nodes -L xa-15/disk`.

### Hint

The label on the node is right, the value in the Deployment is not. Change `spec.template.spec.nodeSelector` with `kubectl -n xa-15 edit deployment cache`.

## Checks

- Deployment cache has 3 ready replicas
- The Pod template has the nodeSelector xa-15/disk=ssd
- Node labels are untouched and all cache Pods run on w1

## Solution

```bash
k -n xa-15 get pods -o wide                       # Pending, no node
k -n xa-15 describe pod -l app=cache | tail -n 5
# 0/3 nodes are available: ... didn't match Pod's node affinity/selector

k -n xa-15 get deploy cache -o jsonpath='{.spec.template.spec.nodeSelector}'   # {"xa-15/disk":"nvme"}
k get nodes -L xa-15/disk                         # w1 has xa-15/disk=ssd

k -n xa-15 patch deployment cache \
  -p '{"spec":{"template":{"spec":{"nodeSelector":{"xa-15/disk":"ssd"}}}}}'

k -n xa-15 rollout status deployment/cache
k -n xa-15 get pods -o wide
```

Why it works: a `nodeSelector` is a hard requirement. The scheduler only considers nodes that carry every listed label with exactly that value. No node has `xa-15/disk=nvme`, so the Pods stay `Pending` for ever; nothing is wrong with the nodes, the image or the kubelet. The events of a pending Pod always state how many nodes were rejected and why. Changing the selector to the value the prepared node really has (`ssd`) changes the Pod template, so the Deployment creates new Pods, and these fit on `w1`.
