---
id: xa-16
title: Publish a Service with the Gateway API
domain: networking
competency: net-gateway
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Gateway API (Kubernetes docs)
    url: https://kubernetes.io/docs/concepts/services-networking/gateway/
  - label: HTTP routing guide
    url: https://gateway-api.sigs.k8s.io/guides/http-routing/
---

## Task

Service `store` (port 80) runs in namespace `xa-16`. Publish it with the Gateway API. The GatewayClass `traefik` already exists.

1. Create a Gateway named `web-gw` in namespace `xa-16` that uses GatewayClass `traefik` and has one listener named `http` with protocol `HTTP` on port `80`.
2. Create an HTTPRoute named `store-route` in namespace `xa-16` that:
   - is attached to Gateway `web-gw`
   - applies to the hostname `store.xa-16.test`
   - sends requests whose path starts with `/shop` to Service `store` on port `80`

## Hints

### Hint

There are no imperative commands for Gateway API objects. The Kubernetes docs page "Gateway API" has a short Gateway and a short HTTPRoute example to copy. Both use `apiVersion: gateway.networking.k8s.io/v1`.

### Hint

The Gateway needs `spec.gatewayClassName` and a `listeners` list (name, protocol, port). The HTTPRoute points at the Gateway with `spec.parentRefs[].name`.

### Hint

In the HTTPRoute, `hostnames` is a list directly under `spec`. Each rule has `matches` (here a `path` with `type: PathPrefix` and `value: /shop`) and `backendRefs` (Service `name` and `port`). Check with `kubectl -n xa-16 get gateway,httproute` and `kubectl -n xa-16 describe httproute store-route`.

## Checks

- Gateway web-gw uses GatewayClass traefik
- Gateway web-gw has a listener http with protocol HTTP on port 80
- HTTPRoute store-route is attached to Gateway web-gw
- HTTPRoute store-route applies to hostname store.xa-16.test
- The route sends path prefix /shop to Service store on port 80

## Solution

```bash
cat <<'EOF' | k apply -f -
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: web-gw
  namespace: xa-16
spec:
  gatewayClassName: traefik
  listeners:
    - name: http
      protocol: HTTP
      port: 80
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: store-route
  namespace: xa-16
spec:
  parentRefs:
    - name: web-gw
  hostnames:
    - store.xa-16.test
  rules:
    - matches:
        - path:
            type: PathPrefix
            value: /shop
      backendRefs:
        - name: store
          port: 80
EOF

k -n xa-16 get gateway,httproute
k -n xa-16 describe httproute store-route
```

Why it works: the Gateway API splits the job of an Ingress into roles. A GatewayClass names the controller (Traefik here). A Gateway asks that controller for an entry point: which ports and protocols to listen on. An HTTPRoute holds the routing rules and attaches itself to a Gateway through `parentRefs`; by default a Gateway accepts routes from its own namespace. A request is matched on hostname, then on the path match of a rule, and is forwarded to the Service in `backendRefs`. In this lab Traefik only serves listeners on its own entry point ports, so the Gateway may not report `Programmed`; the objects are still correct, and that is what is checked.
