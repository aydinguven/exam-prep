---
id: xa-09
title: A Service that answers nobody
domain: troubleshooting
competency: ts-network
host: cp1
minutes: 6
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Debug Services
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/
  - label: EndpointSlices
    url: https://kubernetes.io/docs/concepts/services-networking/endpoint-slices/
---

## Task

In namespace `xa-09`, Deployment `orders` runs two healthy Pods that serve HTTP on port 80. Clients that call the Service `orders` in the same namespace get no answer.

Find the cause and fix it so that requests to Service `orders` on port 80 reach the Pods.

Do not change or recreate the Deployment or its Pods, and keep the Service name, type and port.

## Hints

### Hint

Work from the Service towards the Pods. `kubectl -n xa-09 get svc,pods -o wide` and then look at what the Service has found: `kubectl -n xa-09 get endpointslices`. No addresses means the Service matches no ready Pod.

### Hint

A Service finds its Pods only through labels. Compare `kubectl -n xa-09 describe svc orders` (line **Selector**) with `kubectl -n xa-09 get pods --show-labels`.

### Hint

Correct the selector with `kubectl -n xa-09 edit svc orders` or `kubectl -n xa-09 set selector svc orders app=orders`. Test with a temporary Pod: `kubectl -n xa-09 run t --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 2 orders`.

## Checks

- Service orders is ClusterIP on port 80 and has 2 endpoints
- The Service selector matches the unchanged Pod label app=orders
- A client Pod gets the orders page through the Service

## Solution

```bash
k -n xa-09 get svc,pods -o wide
k -n xa-09 get endpointslices -l kubernetes.io/service-name=orders    # no addresses
k -n xa-09 describe svc orders | grep -i selector                     # app=order
k -n xa-09 get pods --show-labels                                     # app=orders

k -n xa-09 set selector svc orders app=orders

k -n xa-09 get endpointslices -l kubernetes.io/service-name=orders    # two addresses
k -n xa-09 run t --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 2 orders
```

Why it works: a Service does not know about Deployments. It continuously selects Pods whose labels match its selector and the control plane writes the addresses of the ready ones into EndpointSlices, which kube-proxy turns into forwarding rules. The selector said `app=order` while the Pods carry `app=orders`, so the list stayed empty and connections to the ClusterIP went nowhere. Once the selector matches, the two Pod addresses appear in the EndpointSlice and traffic flows. The legacy view `kubectl get endpoints` shows the same thing, but the Endpoints API is deprecated.
