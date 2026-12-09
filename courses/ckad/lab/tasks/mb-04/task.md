---
id: mb-04
title: Switch traffic from blue to green
domain: deployment
competency: dep-strategies
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
  - label: Labels and selectors
    url: https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/
---

## Task

In namespace `mb-04`, Service `dispatch` sends traffic to the Pods of Deployment `dispatch-blue` (image `nginx:1.27`, Pod labels `app=dispatch` and `version=blue`).

Release a new version with a blue/green switch:

1. Create a Deployment named `dispatch-green` with `3` replicas, image `nginx:1.28` and the Pod labels `app=dispatch` and `version=green`.
2. When all green Pods are ready, change Service `dispatch` so that it sends traffic only to the green Pods.

Deployment `dispatch-blue` must keep running with all 3 replicas, but must no longer receive traffic through the Service.

## Hints

### Hint

Generate the new Deployment with `kubectl create deployment dispatch-green --image=nginx:1.28 --replicas=3 --dry-run=client -o yaml` and edit the labels. The generated label is `app=dispatch-green`, which is not what the task asks for.

### Hint

The labels appear in two places that must agree: `spec.selector.matchLabels` and `spec.template.metadata.labels`. Put both `app: dispatch` and `version: green` in each, so that the green Deployment does not claim the blue Pods.

### Hint

A Service sends traffic to whatever its selector matches. `kubectl -n mb-04 set selector service dispatch app=dispatch,version=green` replaces the selector. `kubectl -n mb-04 get endpointslices` and `get pods -o wide` show whether only green Pod IPs are left.

## Checks

- Deployment dispatch-green has 3 ready replicas of image nginx:1.28
- The Pods of dispatch-green carry the labels app=dispatch and version=green
- Service dispatch selects version=green
- The EndpointSlice of Service dispatch holds exactly the 3 green Pod IPs
- Deployment dispatch-blue still has 3 ready replicas of nginx:1.27 and none of its Pods is behind the Service

## Solution

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: dispatch-green
  namespace: mb-04
spec:
  replicas: 3
  selector:
    matchLabels:
      app: dispatch
      version: green
  template:
    metadata:
      labels:
        app: dispatch
        version: green
    spec:
      containers:
      - name: dispatch
        image: nginx:1.28
```

```bash
k apply -f green.yaml
k -n mb-04 rollout status deployment/dispatch-green

k -n mb-04 set selector service dispatch app=dispatch,version=green
k -n mb-04 get endpointslices -l kubernetes.io/service-name=dispatch
k -n mb-04 get pods -o wide --show-labels
```

Why it works: in a blue/green release both versions run side by side at full size, and the Service decides which one gets the traffic. The Service does not know about Deployments, only about Pod labels, so changing `version: blue` to `version: green` in its selector moves all traffic at once: the EndpointSlice is rewritten with the green Pod IPs. Blue stays untouched, which makes the way back a single selector change. The green Deployment needs `version: green` in its own selector as well, otherwise two Deployments would select the same Pods.
