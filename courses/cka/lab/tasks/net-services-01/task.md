---
id: net-services-01
title: Expose a Deployment inside the cluster
domain: networking
competency: net-services
host: cp1
minutes: 5
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Service
    url: https://kubernetes.io/docs/concepts/services-networking/service/
  - label: kubectl expose
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_expose/
---

## Task

In namespace `net-services-01` there is a Deployment named `web` with two Pods. The containers listen on port `80`.

Create a Service named `web-svc` in the same namespace that:

- is only reachable from inside the cluster,
- accepts connections on port `8080`,
- sends them to port `80` of the `web` Pods.

Confirm from a temporary Pod that `http://web-svc:8080` returns the nginx welcome page.

## Hints

### Hint

The default Service type, `ClusterIP`, is the one that is only reachable from inside the cluster.

### Hint

`kubectl expose deployment <name>` copies the Pod selector from the Deployment, so you cannot get the labels wrong. It has one flag for the Service's own port and one for the port of the container.

### Hint

`kubectl -n net-services-01 expose deployment web --name=web-svc --port=8080 --target-port=80`, then look at `kubectl -n net-services-01 get endpointslices`.

## Checks

- Service web-svc is of type ClusterIP
- Service web-svc listens on port 8080 and forwards to targetPort 80
- The EndpointSlice of web-svc lists both web Pods
- A client Pod gets an answer from http://web-svc:8080

## Solution

```bash
k -n net-services-01 expose deployment web --name=web-svc --port=8080 --target-port=80

k -n net-services-01 get svc web-svc -o wide
k -n net-services-01 get endpointslices -l kubernetes.io/service-name=web-svc

k -n net-services-01 run tmp --rm -it --restart=Never --image=busybox:1.36 -- \
  wget -qO- -T 3 http://web-svc:8080
```

Why it works: `--port` is the port of the Service (what clients use), `--target-port` is the port in the Pod. `kubectl expose` reads the selector `app=web` from the Deployment, so the EndpointSlice fills with the two Pod IPs straight away. Without `--type` the Service is a ClusterIP Service, which has a virtual IP that only exists inside the cluster. The name `web-svc` resolves because the test Pod runs in the same namespace.
