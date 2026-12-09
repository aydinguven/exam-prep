---
id: ts-network-02
title: A Service with endpoints that still refuses connections
domain: troubleshooting
competency: ts-network
host: cp1
minutes: 7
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

In namespace `ts-network-02`, Deployment `shop` runs 2 healthy `httpd:2.4` Pods. Clients are told to use `http://shop:8080`, but every request through Service `shop` fails with "connection refused".

Fix it so that clients inside the namespace get an answer from `http://shop:8080`.

The Service must keep listening on port `8080`. Do not change the Deployment.

## Hints

### Hint

Walk the chain in order. Pods ready? Yes. Does the Service have endpoints? `kubectl -n ts-network-02 get endpointslices` shows Pod IPs, so the selector is fine. Then look at the port those endpoints publish.

### Hint

A Service has two port numbers. `port` is where clients connect on the Service. `targetPort` is where the traffic is delivered on the Pod, and it must be a port the container really listens on. Compare `kubectl describe service shop` (TargetPort) with the container's port in `kubectl describe pod`.

### Hint

Test a Pod directly to learn the truth: take a Pod IP from `kubectl get pods -o wide` and try `wget -qO- -T 3 <pod-ip>:80` from a throwaway busybox Pod. Then set `targetPort: 80` with `kubectl edit service shop`.

## Checks

- Service shop listens on port 8080 and its EndpointSlices publish port 80 for 2 Pods
- A client Pod in the namespace gets an answer from http://shop:8080, served by the unchanged httpd:2.4 Deployment

## Solution

```bash
k -n ts-network-02 get pods -o wide               # 2 Running, note a Pod IP
k -n ts-network-02 get endpointslices             # PORTS 8080, two Pod IPs: selector is fine
k -n ts-network-02 describe service shop          # Port 8080/TCP, TargetPort 8080/TCP
k -n ts-network-02 describe pod -l app=shop | grep -i port     # container listens on 80

k -n ts-network-02 patch service shop --type=json \
  -p='[{"op":"replace","path":"/spec/ports/0/targetPort","value":80}]'
# or: k -n ts-network-02 edit service shop   and set targetPort: 80

k -n ts-network-02 get endpointslices             # PORTS 80
k -n ts-network-02 run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://shop:8080
```

Why it works: the Service accepted connections on `port` 8080 and forwarded them to `targetPort` 8080 on the Pods. httpd listens on 80, so the Pod's kernel refused the connection. The selector was right, which is why the EndpointSlice had addresses and the fault was easy to miss: endpoints only prove that Pods were selected, not that the port is correct. Setting `targetPort` to 80 (or to the port's name, `web`) keeps the client-facing port at 8080 and delivers traffic where the server listens.
