---
id: dep-strategies
title: Deployment strategies with plain Kubernetes objects
domain: deployment
competency: dep-strategies
order: 1
minutes: 20
---

## The idea

A deployment strategy answers one question: while version 2 replaces version 1, which Pods receive the traffic? Kubernetes builds only two answers into the Deployment object, `RollingUpdate` and `Recreate`. Blue/green and canary are not fields you can set. You build them yourself from two Deployments, a few labels and one Service.

The rule that makes this possible: a **Service** sends traffic to every ready Pod whose labels match its `selector`, and it does not care which Deployment owns the Pod. So you steer traffic in two ways: change what the selector matches, or change how many matching Pods exist.

| Strategy | How | Rollback | Fits when |
|---|---|---|---|
| RollingUpdate | One Deployment replaces Pods step by step | `kubectl rollout undo` | The default. Both versions may serve at once |
| Recreate | One Deployment stops all Pods, then starts new ones | `kubectl rollout undo`, with downtime again | Two versions must never run together |
| Blue/green | Two Deployments, the Service selector points at one | Point the selector back | You want an instant switch and an instant way back |
| Canary | Two Deployments behind one Service, few new Pods | Scale the canary to 0 | You want to try the new version on a small share first |

## The label design

Everything depends on three sets of labels agreeing with each other.

- The **Pod labels** (`spec.template.metadata.labels`) carry one shared label such as `app: shop` and one label that tells the versions apart: `version: v1` / `version: v2`, or `track: stable` / `track: canary`.
- Each **Deployment selector** (`spec.selector.matchLabels`) contains both labels, so the two Deployments never claim each other's Pods.
- The **Service selector** decides the strategy. Both labels: only one version gets traffic (blue/green). Only the shared label: both get traffic (canary).

`kubectl create deployment` writes `app: <name>` in all three label places and has no option for other labels. Generate the manifest and edit it:

```bash
kubectl create deployment green --image=nginx:1.28 --replicas=3 --dry-run=client -o yaml > green.yaml
```

## Blue/green

Blue is live. The Service `shop` selects `app=shop,version=v1`. Create green next to it:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: green
spec:
  replicas: 3
  selector:
    matchLabels:
      app: shop
      version: v2          # keeps green and blue apart
  template:
    metadata:
      labels:
        app: shop
        version: v2        # what the Service will select
    spec:
      containers:
      - name: web
        image: nginx:1.28
```

Wait until green is ready, then cut over and verify:

```bash
kubectl rollout status deployment/green
kubectl set selector service shop 'app=shop,version=v2'
kubectl get endpointslices -l kubernetes.io/service-name=shop   # only green Pod IPs
kubectl get pods -o wide -L version
```

An EndpointSlice is the list of Pod addresses a Service currently sends traffic to. `kubectl set selector` replaces the whole selector, so name every label. A patch changes one key and keeps the rest:

```bash
kubectl patch service shop -p '{"spec":{"selector":{"version":"v2"}}}'
```

Roll back by running the same command with `v1`. Blue keeps running until you delete it or scale it to 0, which is the price of blue/green: double the Pods for a while.

## Canary

The Service selects only the shared label. A second, small Deployment runs the new image:

```yaml
apiVersion: v1
kind: Service
metadata:
  name: checkout
spec:
  selector:
    app: checkout          # no track label: stable and canary both match
  ports:
  - port: 80
    targetPort: 80
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: checkout-canary
spec:
  replicas: 1
  selector:
    matchLabels:
      app: checkout
      track: canary
  template:
    metadata:
      labels:
        app: checkout
        track: canary
    spec:
      containers:
      - name: web
        image: nginx:1.28
```

The share of traffic is the share of Pods. With 4 stable and 1 canary Pod, about 20% of connections reach the canary. An exam task gives the total and the ratio, so adjust both Deployments:

```bash
kubectl scale deployment checkout-stable --replicas=4
kubectl scale deployment checkout-canary --replicas=1
```

The split is only approximate. The Service picks an endpoint per connection, more or less at random, so the ratio holds over many connections, not for every five requests, and a client that keeps its connection open stays on one Pod.

To promote the canary, put the new image on the stable Deployment and remove the canary. To abort, scale the canary to 0.

```bash
kubectl set image deployment/checkout-stable web=nginx:1.28
kubectl rollout status deployment/checkout-stable
kubectl delete deployment checkout-canary
```

## Recreate and RollingUpdate

Both are set in `spec.strategy` of a single Deployment. `RollingUpdate` is the default and is covered in the next lesson. `Recreate` stops all old Pods, waits until they are gone, then starts the new ones. Use it when the application cannot run two versions side by side, for example after an incompatible schema change.

```bash
kubectl patch deployment ledger -p '{"spec":{"strategy":{"type":"Recreate","rollingUpdate":null}}}'
```

## Exam traps

- Switching to `Recreate` fails with `rollingUpdate: Forbidden` unless the `rollingUpdate` block is removed in the same change (`null` in a patch, deleted lines in `kubectl edit`).
- `spec.selector` of a Deployment cannot be changed after creation. Get the labels right in the manifest, or delete and recreate.
- A Deployment whose selector does not match its own template labels is rejected.
- If the canary's Pods lack the shared label, or the Service selector also names `track`, the canary gets no traffic. Count the addresses in the EndpointSlice.
- Cut over to green only after `rollout status` reports success. A Service skips Pods that are not ready, so switching early can leave it with no endpoints.
- "Blue must stay available for rollback" means: do not delete it and do not scale it down.

## Find it in the docs

- [Deployments: strategy](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/#strategy)
- [Managing workloads: update strategies and canary deployments](https://kubernetes.io/docs/concepts/workloads/management/#canary-deployments)
- [Service](https://kubernetes.io/docs/concepts/services-networking/service/)
- [Labels and selectors](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/)
- [kubectl set selector](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_set/kubectl_set_selector/)

## Try it

The generated label `app=<name>` is enough for a quick blue/green:

```bash
kubectl create namespace try-strategies
kubectl -n try-strategies create deployment blue --image=nginx:1.27 --replicas=2
kubectl -n try-strategies create deployment green --image=nginx:1.28 --replicas=2
kubectl -n try-strategies expose deployment blue --name=shop --port=80
kubectl -n try-strategies get service shop -o wide               # SELECTOR app=blue
kubectl -n try-strategies set selector service shop app=green    # cut over
kubectl -n try-strategies get endpointslices -l kubernetes.io/service-name=shop
kubectl -n try-strategies get pods -o wide -L app

# Canary: give both Pod templates a shared label and select on it
kubectl -n try-strategies patch deployment blue -p '{"spec":{"template":{"metadata":{"labels":{"tier":"web"}}}}}'
kubectl -n try-strategies patch deployment green -p '{"spec":{"template":{"metadata":{"labels":{"tier":"web"}}}}}'
kubectl -n try-strategies set selector service shop tier=web
kubectl -n try-strategies scale deployment blue --replicas=3
kubectl -n try-strategies scale deployment green --replicas=1
kubectl -n try-strategies get endpointslices -l kubernetes.io/service-name=shop   # four addresses
kubectl delete namespace try-strategies
```

Then do the tasks for this topic.
