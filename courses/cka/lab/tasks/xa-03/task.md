---
id: xa-03
title: Expose a Deployment on a fixed node port
domain: networking
competency: net-services
host: cp1
minutes: 5
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Service type NodePort
    url: https://kubernetes.io/docs/concepts/services-networking/service/#type-nodeport
  - label: kubectl expose
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_expose/
---

## Task

Deployment `web` runs in namespace `xa-03` and listens on container port 80.

Create a Service named `web-np` in namespace `xa-03` that:

- is of type `NodePort`
- sends traffic to the Pods of Deployment `web`
- has Service port `80` and target port `80`
- is reachable on port `32103` of every node

Do not change the Deployment.

## Hints

### Hint

`kubectl expose deployment <name>` builds a Service with the right selector for you. Add `--name`, `--type` and `--port`.

### Hint

`kubectl expose` has no flag for the node port, so one is picked at random. Set `spec.ports[0].nodePort` afterwards with `kubectl edit` or `kubectl patch`, or write the YAML with `--dry-run=client -o yaml` and add the field before applying.

### Hint

Test from cp1 with `curl http://w1:32103`. If the Service has no endpoints (`kubectl -n xa-03 get endpointslices`), its selector does not match the Pod labels.

## Checks

- Service web-np is of type NodePort with port 80 and nodePort 32103
- Service web-np has the 2 Pods of Deployment web as endpoints
- The web page is served on port 32103 of node w1

## Solution

```bash
k -n xa-03 expose deployment web --name=web-np --type=NodePort --port=80 --target-port=80 \
  --dry-run=client -o yaml > web-np.yaml
# add under spec.ports[0]:    nodePort: 32103
k apply -f web-np.yaml

# or create first and patch afterwards
k -n xa-03 expose deployment web --name=web-np --type=NodePort --port=80 --target-port=80
k -n xa-03 patch svc web-np --type=json \
  -p '[{"op":"replace","path":"/spec/ports/0/nodePort","value":32103}]'

k -n xa-03 get svc web-np
k -n xa-03 get endpointslices -l kubernetes.io/service-name=web-np
curl http://w1:32103
```

Why it works: a NodePort Service is a ClusterIP Service plus a port that kube-proxy opens on every node. Traffic to `<any node>:32103` is forwarded to the Service and from there to one of the Pods the selector matches. `kubectl expose` copies the selector from the Deployment (`app=web`), so the endpoints are right from the start. `kubectl create service nodeport web-np --node-port=32103` also works but sets the selector to `app=web-np`, which matches nothing until you correct it.
