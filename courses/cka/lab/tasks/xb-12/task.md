---
id: xb-12
title: Migrate an Ingress to the Gateway API
domain: networking
competency: net-gateway
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Gateway API
    url: https://kubernetes.io/docs/concepts/services-networking/gateway/
  - label: HTTPRoute
    url: https://gateway-api.sigs.k8s.io/api-types/httproute/
  - label: Ingress
    url: https://kubernetes.io/docs/concepts/services-networking/ingress/
---

## Task

Namespace `xb-12` has an Ingress named `web` that routes the host `shop.xb-12.example` to two Services. Replace it with Gateway API objects that route the same traffic.

1. Create a Gateway `web-gw` in namespace `xb-12` with GatewayClass `traefik` and one listener: name `http`, protocol `HTTP`, port `80`, hostname `shop.xb-12.example`.
2. Create an HTTPRoute `web` in namespace `xb-12` that is attached to the Gateway `web-gw`, applies to the hostname `shop.xb-12.example`, and has the same path rules and backends as the Ingress (both rules use path type `PathPrefix`).
3. Delete the Ingress `web`.

You are graded on the objects you create. The Gateway does not have to report `Programmed` in this lab.

## Hints

### Hint

Read the old rules first: `kubectl -n xb-12 get ingress web -o yaml`. Each Ingress `path` becomes one entry under `rules` in the HTTPRoute: `matches[].path` holds the path, `backendRefs[]` holds the Service name and port.

### Hint

Both kinds are `apiVersion: gateway.networking.k8s.io/v1`. There are no imperative commands for them; copy the Gateway and HTTPRoute examples from the Kubernetes docs page "Gateway API" and adapt names, hostname and ports. `kubectl explain httproute.spec.rules` helps with field names.

### Hint

The HTTPRoute points at its Gateway with `parentRefs: [{name: web-gw}]` and repeats the host under `hostnames`. An Ingress path type `Prefix` is written `type: PathPrefix` in an HTTPRoute.

## Checks

- Gateway web-gw uses GatewayClass traefik with an HTTP listener named http on port 80 for shop.xb-12.example
- HTTPRoute web is attached to Gateway web-gw for host shop.xb-12.example
- HTTPRoute web sends path prefix /api to Service api on port 8080
- HTTPRoute web sends path prefix / to Service shop on port 80
- Ingress web is removed and the Gateway and HTTPRoute exist

## Solution

```bash
k -n xb-12 get ingress web -o yaml        # /api -> api:8080, / -> shop:80

cat <<'EOF' | k apply -f -
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: web-gw
  namespace: xb-12
spec:
  gatewayClassName: traefik
  listeners:
    - name: http
      protocol: HTTP
      port: 80
      hostname: shop.xb-12.example
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: web
  namespace: xb-12
spec:
  parentRefs:
    - name: web-gw
  hostnames:
    - shop.xb-12.example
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
        - name: shop
          port: 80
EOF

k -n xb-12 get gateway,httproute
k -n xb-12 delete ingress web
```

Why it works: the Gateway API splits what an Ingress does into two objects. The Gateway is the entry point: it names the controller through its GatewayClass and declares listeners (protocol, port, hostname). The HTTPRoute holds the routing rules and attaches itself to a Gateway through `parentRefs`. Each Ingress path maps to one HTTPRoute rule with a `PathPrefix` match and a `backendRefs` entry carrying the Service name and Service port. A Gateway accepts routes from its own namespace by default, so no extra permission is needed here. Once the routes exist, the Ingress is redundant and is removed.
