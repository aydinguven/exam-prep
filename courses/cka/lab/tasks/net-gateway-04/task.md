---
id: net-gateway-04
title: Redirect HTTP to HTTPS with an HTTPRoute filter
domain: networking
competency: net-gateway
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: HTTP redirects and rewrites
    url: https://gateway-api.sigs.k8s.io/guides/user-guides/http-redirect-rewrite/
  - label: Gateway API
    url: https://kubernetes.io/docs/concepts/services-networking/gateway/
---

## Task

In namespace `net-gateway-04` the Gateway `web-gw` has a listener named `http` on port `80`. The site `web.example.test` must be reachable over HTTPS only.

Create an HTTPRoute named `to-https` in the namespace that:

- attaches to the listener `http` of Gateway `web-gw`,
- applies to the hostname `web.example.test`,
- answers every request with a redirect to the scheme `https`, using status code `301`,
- sends nothing to a backend.

The lab's controller does not have to serve the route. The objects are checked, not live traffic.

## Hints

### Hint

What an ingress controller did with a redirect annotation is a `filters` entry in a rule of an HTTPRoute. There is no command that creates an HTTPRoute: write the YAML.

### Hint

One listener of a Gateway is chosen with `sectionName` in the route's `parentRefs`.

### Hint

The rule has only `filters`, no `matches` and no `backendRefs`. The filter has `type: RequestRedirect` and a `requestRedirect` block with `scheme` and `statusCode`. The page "HTTP redirects and rewrites" on the Gateway API site has this example.

## Checks

- HTTPRoute to-https is attached to the listener http of Gateway web-gw
- HTTPRoute to-https is for hostname web.example.test
- A rule has a RequestRedirect filter to the scheme https with status code 301
- No rule of the route has a backend

## Solution

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: to-https
  namespace: net-gateway-04
spec:
  parentRefs:
  - name: web-gw
    sectionName: http
  hostnames:
  - web.example.test
  rules:
  - filters:
    - type: RequestRedirect
      requestRedirect:
        scheme: https
        statusCode: 301
```

```bash
k apply -f to-https.yaml
k -n net-gateway-04 describe httproute to-https
```

Why it works: a rule without `matches` applies to every path, and `sectionName: http` limits the route to the plain HTTP listener. The `RequestRedirect` filter makes the Gateway answer by itself with `301` and a `Location` header that has the scheme `https`, so no backend is needed. The HTTPS listener would carry a second route with the real `backendRefs`.
