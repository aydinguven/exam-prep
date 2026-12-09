---
id: mb-03
title: Publish an application on a fixed node port
domain: networking
competency: svc-services
host: cp1
minutes: 5
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Service
    url: https://kubernetes.io/docs/concepts/services-networking/service/
  - label: Service type NodePort
    url: https://kubernetes.io/docs/concepts/services-networking/service/#type-nodeport
---

## Task

In namespace `mb-03`, Deployment `tracking-web` runs 2 Pods. Their container declares a port with the name `web`.

Create a Service named `tracking-public` that makes these Pods reachable from outside the cluster:

- type `NodePort`
- Service port `8080`
- target port: the container port, referenced by its name `web` and not by its number
- node port `32303`

## Hints

### Hint

`kubectl expose deployment <name>` creates a Service with the right selector. It has flags for the Service name, type, port and target port. Look at `kubectl expose -h` to see which of the four values it cannot set.

### Hint

`--target-port` accepts a port name as well as a number. There is no flag for the node port: the API server picks a free one, and you change it afterwards with `kubectl edit service` or `kubectl patch`.

### Hint

The field is `spec.ports[0].nodePort`. Test from `cp1` with `curl -m 5 http://w1:32303`: a NodePort answers on every node's address.

## Checks

- Service tracking-public is of type NodePort with Service port 8080
- Its target port is the named port web and its node port is 32303
- The EndpointSlice of the Service lists the 2 tracking-web Pods on port 80
- cp1 gets an HTTP answer from node w1 on port 32303

## Solution

```bash
k -n mb-03 expose deployment tracking-web --name=tracking-public \
  --type=NodePort --port=8080 --target-port=web
k -n mb-03 patch service tracking-public --type=json \
  -p '[{"op":"replace","path":"/spec/ports/0/nodePort","value":32303}]'

k -n mb-03 get service tracking-public        # 8080:32303/TCP
k -n mb-03 get endpointslices                 # two Pod IPs, port 80
curl -s -m 5 http://w1:32303 | head -n 4
```

Why it works: `kubectl expose` copies the Deployment's selector into the Service, so the Service finds the two Pods. A `targetPort` given as a name is looked up in each Pod's container ports, where `web` is 80; that is why the EndpointSlice shows port 80 although the Service never mentions the number. With type `NodePort`, kube-proxy opens the same port on every node and forwards it to the Pods, also from a node that runs none of them. The port must be in the cluster's node port range (30000 to 32767 by default) and is chosen at random unless `nodePort` is set.
