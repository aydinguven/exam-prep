---
id: xb-09
title: A Service that reaches no Pod
domain: troubleshooting
competency: ts-network
host: cp1
minutes: 5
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

In namespace `xb-09`, Deployment `shop` runs two healthy nginx Pods, but requests to Service `shop` on port 80 get no answer.

Find the cause and fix it so that `http://shop` works from other Pods in the namespace.

The Deployment is correct and must not be changed. The Service must keep its name, its selector and its port `80`.

## Hints

### Hint

Follow the path of a request: Service, then EndpointSlice, then Pod. `kubectl -n xb-09 get endpointslices` shows what the Service currently forwards to. Look at the PORTS and ENDPOINTS columns.

### Hint

The selector is fine, the Pods are found. Compare the Service's `targetPort` (`kubectl -n xb-09 describe svc shop`) with the ports the container declares (`kubectl -n xb-09 get deploy shop -o yaml`). A `targetPort` may be a number or a name.

### Hint

A named `targetPort` must match the `name` of a container port exactly. Change it with `kubectl -n xb-09 edit svc shop` or `kubectl patch`.

## Checks

- Service shop answers on port 80 from inside the cluster
- The EndpointSlice of Service shop lists two endpoints on port 80
- Service shop still selects app=shop on port 80 and Deployment shop still runs 2 replicas of nginx:1.27 with ready endpoints

## Solution

```bash
k -n xb-09 get pods -o wide                   # 2 Running
k -n xb-09 get endpointslices                 # no usable port for shop
k -n xb-09 describe svc shop                  # TargetPort: web/TCP
k -n xb-09 get deploy shop -o jsonpath='{.spec.template.spec.containers[0].ports}'
# [{"containerPort":80,"name":"http","protocol":"TCP"}]

k -n xb-09 patch svc shop --type=json -p '[{"op":"replace","path":"/spec/ports/0/targetPort","value":"http"}]'

k -n xb-09 get endpointslices                 # port 80, two endpoints
k -n xb-09 run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://shop
```

Why it works: a Service forwards its `port` to the `targetPort` of the selected Pods. Here the target was the name `web`, and no container port has that name (the container calls its port `http`). The selector matched, so the Pods were found, but Kubernetes could not work out a port number for them, and the EndpointSlice had nothing to send traffic to. Setting `targetPort` to `http` (or to the number `80`) lets the EndpointSlice fill in port 80, and kube-proxy starts forwarding.
