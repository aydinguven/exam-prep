---
id: net-services-03
title: Add a headless Service and change a Service type
domain: networking
competency: net-services
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Headless Services
    url: https://kubernetes.io/docs/concepts/services-networking/service/#headless-services
  - label: Service type NodePort
    url: https://kubernetes.io/docs/concepts/services-networking/service/#type-nodeport
---

## Task

Namespace `net-services-03` contains two Deployments, `peers` (three Pods) and `front` (two Pods). All containers listen on port `80`.

1. The `peers` Pods must be able to find each other individually. Create a Service named `peers-hl` with port `80` for them that has **no cluster IP**, so that the DNS name `peers-hl` resolves to the IP addresses of the Pods themselves.
2. The existing Service `front` is of type ClusterIP. Change it, without deleting it, so that it is also reachable on every node on port `31280`.

## Hints

### Hint

A Service without a virtual IP is called headless. It is an ordinary ClusterIP Service whose `clusterIP` field is set to `None`. That field cannot be changed after creation, so set it when you create the Service.

### Hint

`kubectl expose deployment peers --name=peers-hl --port=80 --cluster-ip=None` creates it. `kubectl get svc` then shows `None` in the CLUSTER-IP column.

### Hint

For part 2, `kubectl edit svc front`: change `type: ClusterIP` to `type: NodePort` and add `nodePort: 31280` to the entry under `ports:`.

## Checks

- Service peers-hl is headless (clusterIP None) with port 80
- The EndpointSlice of peers-hl lists all three peers Pods
- A client Pod reaches a peers Pod through the name peers-hl
- Service front is of type NodePort with nodePort 31280
- A client Pod gets an answer from node w2 on port 31280

## Solution

```bash
# 1. Headless Service
k -n net-services-03 expose deployment peers --name=peers-hl --port=80 --cluster-ip=None
k -n net-services-03 get svc peers-hl
k -n net-services-03 get endpointslices -l kubernetes.io/service-name=peers-hl
k -n net-services-03 run tmp --rm -it --restart=Never --image=busybox:1.36 -- \
  nslookup peers-hl.net-services-03.svc.cluster.local      # three Pod IPs

# 2. Change the type in place
k -n net-services-03 patch svc front \
  -p '{"spec":{"type":"NodePort","ports":[{"port":80,"nodePort":31280}]}}'
k -n net-services-03 get svc front
curl http://w2:31280
```

Why it works: with `clusterIP: None` no virtual IP is allocated and kube-proxy does nothing for the Service. CoreDNS answers the Service name with one address record per ready Pod, taken from the EndpointSlice, so a client connects to a Pod directly. For `front`, the type of a Service can be changed in place: the patch (or `kubectl edit`) switches it to NodePort and fixes the node port, while the ClusterIP and the name stay the same. In the patch, the entry in `ports` is matched by its `port` value, so only `nodePort` is added to it.
