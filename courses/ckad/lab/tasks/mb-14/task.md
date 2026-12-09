---
id: mb-14
title: Two mistakes in the customer portal Ingress
domain: networking
competency: svc-ingress
host: cp1
minutes: 7
difficulty: 3
kind: troubleshoot
snapshot: false
docs:
  - label: Ingress
    url: https://kubernetes.io/docs/concepts/services-networking/ingress/
  - label: Service
    url: https://kubernetes.io/docs/concepts/services-networking/service/
---

## Task

In namespace `mb-14`, the Ingress `portal` (class `traefik`) publishes the customer portal under the host `track.parcels.example.com`. It is meant to route:

- every request below `/api`, for example `/api/v1/parcels/0042`, to Service `portal-api`
- every other request to Service `portal-web`

Both paths must match by prefix. The Deployments and Services in the namespace are correct, but the Ingress has two mistakes: requests below `/api`, such as `/api/v1/parcels/0042`, do not reach the API, and the web pages do not load at all.

Find both mistakes and fix them in the Ingress `portal`. Do not change, create or delete any other object, and keep the class, the host and the two paths as they are.

## Hints

### Hint

`kubectl -n mb-14 get ingress portal -o yaml` shows each path with its path type and backend. Read every field of both paths against the task text and against `kubectl -n mb-14 get service`.

### Hint

An Ingress backend names a Service and one of that Service's own ports, the one in the PORT(S) column of `kubectl get service`, not the port the container listens on. And there are three path types: only one of them matches everything below a path.

### Hint

Path `/api` uses `pathType: Exact`, which matches only `/api` itself: change it to `Prefix`. Path `/` sends traffic to port 80 of `portal-web`, but that Service listens on `8080`. `kubectl -n mb-14 edit ingress portal` fixes both at once.

## Checks

- Path /api of host track.parcels.example.com has path type Prefix and points at Service portal-api port 9000
- Path / of host track.parcels.example.com has path type Prefix and points at Service portal-web port 8080
- Class traefik and the host are kept, every backend port is a port its Service exposes, and the Services are unchanged

## Solution

```bash
k -n mb-14 get ingress portal -o yaml
k -n mb-14 get service                        # portal-api 9000/TCP, portal-web 8080/TCP
k -n mb-14 edit ingress portal
```

In the editor, change the two marked lines so that the rules read:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: portal
  namespace: mb-14
spec:
  ingressClassName: traefik
  rules:
  - host: track.parcels.example.com
    http:
      paths:
      - path: /api
        pathType: Prefix          # was Exact
        backend:
          service:
            name: portal-api
            port:
              number: 9000
      - path: /
        pathType: Prefix
        backend:
          service:
            name: portal-web
            port:
              number: 8080        # was 80
```

```bash
k -n mb-14 describe ingress portal            # both backends list a Pod address
```

Why it works: `pathType: Exact` matches only the path itself, so `/api/v1/parcels/0042` did not match `/api` and fell through to the `/` rule. With `Prefix` it matches `/api` and every path below it, split at the slashes, and the longer matching prefix wins over `/`. An Ingress backend points at a Service, so its port must be one the Service exposes; the controller then uses the Service's EndpointSlices to reach the Pods on the `targetPort`. Port 80 is where nginx listens inside the Pods, but `portal-web` only offers 8080, so the controller had no backend for `/`. The API server checks neither the path type you meant nor whether the port exists, which is why the Ingress was accepted with both mistakes.
