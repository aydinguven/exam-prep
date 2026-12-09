---
id: net-gateway-01
title: Publish a Service with a Gateway and an HTTPRoute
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
  - label: HTTP routing
    url: https://gateway-api.sigs.k8s.io/guides/user-guides/http-routing/
---

## Task

Namespace `net-gateway-01` contains a Service named `web` on port `80`. Publish it with the Gateway API. Create both objects in namespace `net-gateway-01`:

1. A Gateway named `web-gw` that uses the GatewayClass `traefik` and has one listener named `http` for protocol `HTTP` on port `80`.
2. An HTTPRoute named `web-route` that is attached to Gateway `web-gw`, applies to the hostname `web.example.test`, and sends all requests (path prefix `/`) to Service `web` on port `80`.

In this lab the Gateway may not reach the status `Programmed`, because Traefik only listens on its own ports. Only the objects you write are checked.

## Hints

### Hint

There is no `kubectl create gateway`. Copy the Gateway and HTTPRoute examples from the Gateway API page in the Kubernetes docs into a file and change the names. Both kinds use `apiVersion: gateway.networking.k8s.io/v1`.

### Hint

The Gateway points at its class with `spec.gatewayClassName`. The HTTPRoute points at the Gateway with `spec.parentRefs` (a list with `name:`). Host names go in `spec.hostnames`.

### Hint

Inside `spec.rules`, a rule has `matches` (with `path.type: PathPrefix` and `path.value: /`) and `backendRefs` (with `name: web` and `port: 80`).

## Checks

- Gateway web-gw uses gatewayClassName traefik
- Gateway web-gw has a listener named http for protocol HTTP on port 80
- HTTPRoute web-route is attached to Gateway web-gw
- HTTPRoute web-route is for hostname web.example.test
- Path prefix / goes to Service web on port 80

## Solution

```bash
k get gatewayclass

cat > gw.yaml <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: web-gw
  namespace: net-gateway-01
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
  name: web-route
  namespace: net-gateway-01
spec:
  parentRefs:
  - name: web-gw
  hostnames:
  - web.example.test
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /
    backendRefs:
    - name: web
      port: 80
EOF
k apply -f gw.yaml

k -n net-gateway-01 get gateway,httproute
k -n net-gateway-01 describe httproute web-route
```

Why it works: the Gateway says where traffic enters (class, protocol, port), and the HTTPRoute says what happens to it (host, path, backend). `parentRefs` attaches the route to the Gateway. Because both are in the same namespace, the listener's default `allowedRoutes` (same namespace only) admits the route. A rule with path prefix `/` matches every request for the host and forwards it to Service `web` on its Service port 80.
