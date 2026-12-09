---
id: svc-ingress-03
title: An Ingress that leads nowhere
domain: networking
competency: svc-ingress
host: cp1
minutes: 6
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Ingress
    url: https://kubernetes.io/docs/concepts/services-networking/ingress/
  - label: Debug Services
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/
---

## Task

In namespace `svc-ingress-03`, Deployment `checkout` runs 2 healthy Pods behind a Service. The Ingress `checkout` is meant to send requests for `pay.example.com/checkout` to that application, but the Ingress controller has no working backend for it and answers every request with an error.

The Deployment and its Service are correct. Find the one mistake in the Ingress `checkout` and fix it.

Do not change the Deployment or the Service, do not create another Service, and leave every other field of the Ingress as it is.

## Hints

### Hint

`kubectl -n svc-ingress-03 describe ingress checkout` prints every path with its backend. A healthy backend is followed by the addresses of its Pods. Read what follows the backend of `/checkout` here.

### Hint

An Ingress backend names a Service of the same namespace and one of that Service's ports. Compare both with `kubectl -n svc-ingress-03 get service`.

### Hint

The backend names a Service that does not exist. The real Service has a slightly different name. Correct `backend.service.name` with `kubectl edit ingress checkout`.

## Checks

- Path /checkout of host pay.example.com points at Service checkout-svc
- Class traefik, path type Prefix and backend port 8080 are unchanged on the corrected rule
- Service checkout-svc is still the only Service in the namespace and the Ingress backend leads to its 2 Pods

## Solution

```bash
k -n svc-ingress-03 describe ingress checkout     # checkout:8080 (<error: ... "checkout" not found>)
k -n svc-ingress-03 get service                   # the Service is called checkout-svc, port 8080

k -n svc-ingress-03 patch ingress checkout --type=json \
  -p '[{"op":"replace","path":"/spec/rules/0/http/paths/0/backend/service/name","value":"checkout-svc"}]'

k -n svc-ingress-03 describe ingress checkout     # checkout-svc:8080 (two Pod addresses)
```

`kubectl edit ingress checkout` and changing `name: checkout` under `backend.service` to `name: checkout-svc` does the same. The corrected rule:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: checkout
  namespace: svc-ingress-03
spec:
  ingressClassName: traefik
  rules:
  - host: pay.example.com
    http:
      paths:
      - path: /checkout
        pathType: Prefix
        backend:
          service:
            name: checkout-svc
            port:
              number: 8080
```

Why it works: the API server does not verify that the Service named in an Ingress backend exists, so a typo is accepted without a warning and only shows up when traffic arrives: the controller finds no Service, has no Pod to send the request to, and returns an error. `kubectl describe ingress` looks the backend up for you and prints the error next to the path. The Deployment is called `checkout`, but an Ingress routes to a Service, and the Service here is `checkout-svc`. With the right name the controller finds the Service's endpoints and forwards the request to port 8080 of the Service.
