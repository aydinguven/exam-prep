---
id: ma-04
title: A Service that finds no Pods
domain: networking
competency: svc-services
host: cp1
minutes: 6
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Debug Services
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/
  - label: Service
    url: https://kubernetes.io/docs/concepts/services-networking/service/
---

## Task

In namespace `ma-04`, Deployment `inventory` runs 2 healthy Pods that serve HTTP on port `80`. Other Pods in the namespace call `http://inventory` and get no answer.

Find the cause and fix it in Service `inventory`. The Service keeps its name and its port `80`. Do not change the Deployment or its Pods.

## Hints

### Hint

`kubectl -n ma-04 get endpointslices` shows which Pod addresses stand behind the Service. An empty list means the Service selects no Pod.

### Hint

Compare the selector of the Service (`kubectl -n ma-04 describe service inventory`) with the labels of the Pods (`kubectl -n ma-04 get pods --show-labels`). Every key and value in the selector must be present on a Pod.

### Hint

The selector asks for `tier=api`, the Pods carry `tier=backend`. Correct the value with `kubectl -n ma-04 edit service inventory`.

## Checks

- Service inventory has 2 endpoints
- The endpoints are the Pods of Deployment inventory, which still carry app=inventory and tier=backend
- A client Pod in the namespace gets an answer from http://inventory

## Solution

```bash
k -n ma-04 get endpointslices                 # no addresses
k -n ma-04 describe service inventory         # Selector: app=inventory,tier=api
k -n ma-04 get pods --show-labels             # app=inventory,tier=backend

k -n ma-04 patch service inventory -p '{"spec":{"selector":{"app":"inventory","tier":"backend"}}}'

k -n ma-04 get endpointslices                 # two addresses, port 80
k -n ma-04 run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://inventory
```

Why it works: a Service sends traffic to the Pods whose labels contain every key and value of its selector. One value was wrong, so no Pod matched, the EndpointSlice stayed empty and connections to the Service address had nowhere to go. After the selector matches the Pod labels, the control plane fills the EndpointSlice with the two Pod addresses and the Service answers. Changing the Pod labels instead would also create a match, but the labels belong to the Deployment's Pod template and other objects may rely on them.
