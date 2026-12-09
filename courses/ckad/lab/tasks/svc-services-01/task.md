---
id: svc-services-01
title: A Service that refuses every connection
domain: networking
competency: svc-services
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

In namespace `svc-services-01`, Deployment `orders` runs 2 healthy nginx Pods that listen on port `80`. Other Pods in the namespace are meant to reach them at `http://orders:8080`, but every request is refused.

Find the cause and fix the Service `orders`. Clients must keep using port `8080`. Do not change the Deployment or its Pods.

## Hints

### Hint

The Service finds the Pods, so its selector is fine: `kubectl -n svc-services-01 get endpointslices` lists two addresses. Look at the port next to them.

### Hint

A Service has two port numbers. `port` is what clients connect to on the Service. `targetPort` is the port on the Pod that the traffic is sent to. `kubectl describe service orders` shows both.

### Hint

The containers listen on 80, so `targetPort` must be `80` while `port` stays `8080`. Change it with `kubectl edit service orders`.

## Checks

- Service orders still listens on port 8080
- The EndpointSlice of Service orders points at port 80 on 2 Pods
- A client Pod in the namespace gets an answer from http://orders:8080

## Solution

```bash
k -n svc-services-01 describe service orders      # Port 8080/TCP, TargetPort 8080/TCP
k -n svc-services-01 get endpointslices           # two Pod IPs, port 8080: nothing listens there

k -n svc-services-01 patch service orders --type=json \
  -p '[{"op":"replace","path":"/spec/ports/0/targetPort","value":80}]'

k -n svc-services-01 get endpointslices           # port 80 now
k -n svc-services-01 run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://orders:8080
```

Why it works: the Service selected the right Pods, which is why the EndpointSlice had addresses, but it forwarded to port 8080 on them, where nginx does not listen, so the connection was refused by the Pod. `targetPort` is the container's port and `port` is the Service's own; they do not have to be equal. Setting `targetPort: 80` keeps the address clients use (`orders:8080`) and sends the traffic to where the application listens.
