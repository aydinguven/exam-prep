---
id: ts-network-01
title: A Service that reaches no Pods
domain: troubleshooting
competency: ts-network
host: cp1
minutes: 6
difficulty: 1
kind: troubleshoot
snapshot: false
docs:
  - label: Debug Services
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/
  - label: Service
    url: https://kubernetes.io/docs/concepts/services-networking/service/
---

## Task

In namespace `ts-network-01`, Deployment `api` runs 2 healthy nginx Pods. Other Pods in the namespace should reach them through Service `api` on port `80`, but every request to `http://api` fails.

Find the cause and fix the Service. Do not change the Deployment or its Pods.

## Hints

### Hint

The Pods are fine, so look at the link between the Service and the Pods. A Service sends traffic only to the Pods listed in its EndpointSlices: `kubectl -n ts-network-01 get endpointslices`. `kubectl describe service api` shows the same thing in its **Endpoints** line.

### Hint

No endpoints means the Service's selector matches no ready Pod. Put the two side by side: `kubectl get service api -o wide` shows the selector, `kubectl get pods --show-labels` shows the labels.

### Hint

Every key and value in the selector must match exactly. Correct the selector with `kubectl edit service api`, or with `kubectl set selector service api 'app=api,tier=backend'`.

## Checks

- The EndpointSlices of Service api list the 2 Pods of Deployment api, whose labels are unchanged
- A client Pod in the namespace gets an answer from http://api

## Solution

```bash
k -n ts-network-01 get pods --show-labels         # app=api,tier=backend
k -n ts-network-01 get service api -o wide        # SELECTOR app=api,tier=back-end
k -n ts-network-01 get endpointslices             # ENDPOINTS <unset>

k -n ts-network-01 set selector service api 'app=api,tier=backend'

k -n ts-network-01 get endpointslices             # two Pod IPs
k -n ts-network-01 run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://api
```

Why it works: a Service does not know about Deployments. It continuously selects Pods by label, and the control plane writes the IPs of the matching ready Pods into EndpointSlices, which kube-proxy turns into forwarding rules. The selector asked for `tier=back-end` while the Pods carry `tier=backend`, so the EndpointSlice was empty and connections to the ClusterIP were refused. Once the selector matches, the endpoints appear within a second and the Service works. Changing the Pod labels would also have filled the endpoints, but the task forbids touching the Deployment, and in a Deployment the labels are tied to its own selector.
