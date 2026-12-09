---
id: f-objects-01
title: Put a Service in front of a Deployment
domain: foundations
competency: f-objects
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Service
    url: https://kubernetes.io/docs/concepts/services-networking/service/
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
  - label: Labels and selectors
    url: https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/
---

## Task

In namespace `f-objects-01`:

1. Create a Deployment named `web` with image `nginx:1.27` and `2` replicas.
2. Create a Service named `web-svc` of type `ClusterIP` that sends traffic to the Pods of that Deployment. The Service listens on port `8080` and forwards to port `80` of the containers.

Other Pods in the namespace must be able to fetch `http://web-svc:8080`. Prove it to yourself with a temporary `busybox:1.36` Pod before you run the check.

## Hints

### Hint

`kubectl create deployment` makes the Deployment. `kubectl expose deployment` makes a Service whose selector is copied from the Deployment, so the labels match without you typing them.

### Hint

`kubectl expose` has `--name` for the Service name, `--port` for the port of the Service and `--target-port` for the port the container listens on. nginx listens on 80.

### Hint

Verify the wiring with `kubectl -n f-objects-01 get endpointslices`: it must show two Pod IPs. Then test from inside: `kubectl -n f-objects-01 run tmp --image=busybox:1.36 --rm -it --restart=Never -- wget -qO- http://web-svc:8080`.

## Checks

- Deployment web runs image nginx:1.27 with 2 ready replicas
- Service web-svc is of type ClusterIP with port 8080 and target port 80
- Service web-svc has 2 Pod addresses in its EndpointSlice
- A busybox client Pod in the namespace gets an answer from http://web-svc:8080

## Solution

```bash
k -n f-objects-01 create deployment web --image=nginx:1.27 --replicas=2
k -n f-objects-01 expose deployment web --name=web-svc --port=8080 --target-port=80

k -n f-objects-01 get pods --show-labels
k -n f-objects-01 get svc web-svc -o wide
k -n f-objects-01 get endpointslices -l kubernetes.io/service-name=web-svc

k -n f-objects-01 run tmp --image=busybox:1.36 --rm -it --restart=Never -- wget -qO- http://web-svc:8080
```

Why it works: `create deployment web` labels its Pods `app=web` and uses the same label as the Deployment's selector. `expose` reads that selector and writes it into the new Service, so the Service selects exactly those Pods; their IPs appear in the EndpointSlice once they are Ready. Clients connect to the Service's `port` (8080) and kube-proxy forwards the connection to the `targetPort` (80) of one of the Pods. The name `web-svc` resolves through CoreDNS for any Pod in the same namespace. `--rm -it --restart=Never` gives a client Pod that prints the page and is deleted when the command ends.
