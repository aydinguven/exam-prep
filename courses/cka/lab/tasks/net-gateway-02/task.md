---
id: net-gateway-02
title: Split traffic between two versions by weight
domain: networking
competency: net-gateway
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: HTTP traffic splitting
    url: https://gateway-api.sigs.k8s.io/guides/user-guides/traffic-splitting/
  - label: Gateway API (Kubernetes docs)
    url: https://kubernetes.io/docs/concepts/services-networking/gateway/
---

## Task

Namespace `net-gateway-02` runs two versions of an application behind the Services `app-v1` and `app-v2`, both on port `80`. A Gateway named `app-gw` already exists in the namespace.

The new version must receive a small share of the traffic first. Create an HTTPRoute named `app-split` in namespace `net-gateway-02` that:

- is attached to Gateway `app-gw`,
- applies to the hostname `app.example.test`,
- sends `80` percent of the requests to `app-v1` and `20` percent to `app-v2`, both on port `80`, in a single rule.

## Hints

### Hint

One rule of an HTTPRoute can list several Services under `backendRefs`. Each entry can carry a number that sets its share of the traffic.

### Hint

The field is `weight`. The shares are proportional, so weights `80` and `20` give 80 and 20 percent. The traffic splitting guide on gateway-api.sigs.k8s.io has an example you can copy.

### Hint

The route needs `parentRefs` with `name: app-gw` and `hostnames` with `app.example.test`. A rule without `matches` applies to every path, which is what is wanted here.

## Checks

- HTTPRoute app-split is attached to Gateway app-gw
- HTTPRoute app-split is for hostname app.example.test
- Backend app-v1 on port 80 has weight 80
- Backend app-v2 on port 80 has weight 20
- Both backends are in the same rule

## Solution

```bash
k -n net-gateway-02 get gateway,svc

cat > split.yaml <<'EOF'
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: app-split
  namespace: net-gateway-02
spec:
  parentRefs:
  - name: app-gw
  hostnames:
  - app.example.test
  rules:
  - backendRefs:
    - name: app-v1
      port: 80
      weight: 80
    - name: app-v2
      port: 80
      weight: 20
EOF
k apply -f split.yaml

k -n net-gateway-02 describe httproute app-split
```

Why it works: all `backendRefs` of one rule share the requests that match the rule, in proportion to their `weight`. With 80 and 20, four out of five requests go to `app-v1`. The rule has no `matches`, so the API fills in the default match, path prefix `/`, and the rule covers every request for the host. To shift more traffic later you only change the two numbers. Setting a weight to `0` takes a backend out without removing it.
