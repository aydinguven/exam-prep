---
id: net-gateway-03
title: Migrate an Ingress to the Gateway API
domain: networking
competency: net-gateway
host: cp1
minutes: 12
difficulty: 3
kind: build
snapshot: false
docs:
  - label: Migrating from Ingress
    url: https://gateway-api.sigs.k8s.io/guides/getting-started/migrating-from-ingress/
  - label: Gateway API (Kubernetes docs)
    url: https://kubernetes.io/docs/concepts/services-networking/gateway/
  - label: Ingress
    url: https://kubernetes.io/docs/concepts/services-networking/ingress/
---

## Task

Namespace `net-gateway-03` contains an Ingress named `store` that publishes a web shop over HTTPS. The team is moving to the Gateway API.

Replace the Ingress with Gateway API objects in the same namespace that keep the same host name, the same paths with the same backends, and the same TLS certificate:

1. A Gateway named `store-gw` with GatewayClass `traefik` and one listener: protocol `HTTPS`, port `443`, restricted to the host name used by the Ingress, terminating TLS with the Secret the Ingress uses.
2. An HTTPRoute named `store-route`, attached to `store-gw`, for the same host name, with one rule per path of the Ingress, each going to the same Service and port as before.
3. When both objects exist, delete Ingress `store`.

In this lab the Gateway may not reach the status `Programmed`. Only the objects you write are checked.

## Hints

### Hint

Start by reading what you have to reproduce: `kubectl -n net-gateway-03 get ingress store -o yaml`. Note the host, the TLS Secret, and for each path its path type, Service name and port number.

### Hint

The parts of an Ingress land in two places. Class, port and certificate go on the Gateway: `gatewayClassName`, and a listener with `protocol: HTTPS`, `port: 443`, `hostname` and `tls.certificateRefs`. Host and paths go on the HTTPRoute: `hostnames`, and `rules` with `matches` and `backendRefs`.

### Hint

Ingress `pathType: Prefix` becomes `type: PathPrefix` in the route. `backend.service.port.number: 8080` becomes `port: 8080` next to the `name` under `backendRefs`. The "Migrating from Ingress" guide shows a complete TLS listener.

## Checks

- Gateway store-gw uses gatewayClassName traefik
- Gateway store-gw has an HTTPS listener on port 443 for store.example.test with certificate Secret store-tls
- HTTPRoute store-route is attached to Gateway store-gw
- HTTPRoute store-route is for hostname store.example.test
- Path prefix /api goes to Service api on port 8080
- Path prefix / goes to Service front on port 80
- Ingress store has been deleted

## Solution

```bash
k -n net-gateway-03 get ingress store -o yaml
# host store.example.test, TLS Secret store-tls
# /api (Prefix) -> api:8080     / (Prefix) -> front:80

cat > store.yaml <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: store-gw
  namespace: net-gateway-03
spec:
  gatewayClassName: traefik
  listeners:
  - name: https
    protocol: HTTPS
    port: 443
    hostname: store.example.test
    tls:
      mode: Terminate
      certificateRefs:
      - kind: Secret
        name: store-tls
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: store-route
  namespace: net-gateway-03
spec:
  parentRefs:
  - name: store-gw
  hostnames:
  - store.example.test
  rules:
  - matches:
    - path:
        type: PathPrefix
        value: /api
    backendRefs:
    - name: api
      port: 8080
  - matches:
    - path:
        type: PathPrefix
        value: /
    backendRefs:
    - name: front
      port: 80
EOF
k apply -f store.yaml

k -n net-gateway-03 get gateway,httproute
k -n net-gateway-03 describe httproute store-route
k -n net-gateway-03 delete ingress store
```

Why it works: the Gateway API splits what the Ingress held in one object. The entry point (class, HTTPS on 443, host name, certificate) moves to a Gateway listener, where `tls.certificateRefs` replaces `spec.tls[].secretName`. The routing (host, paths, backends) moves to the HTTPRoute, which is tied to the Gateway through `parentRefs`. Each Ingress path becomes one rule with a `PathPrefix` match and a `backendRefs` entry carrying the same Service name and Service port. The more specific prefix `/api` wins over `/` whatever the order of the rules. The Ingress is deleted last, so the old route stays in place until the new one exists.
