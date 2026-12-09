---
id: mb-09
title: Lock down a namespace around its database
domain: networking
competency: svc-netpol
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Network Policies
    url: https://kubernetes.io/docs/concepts/services-networking/network-policies/
  - label: Default deny all ingress traffic
    url: https://kubernetes.io/docs/concepts/services-networking/network-policies/#default-deny-all-ingress-traffic
---

## Task

Namespace `mb-09` runs four applications, each a Deployment whose Pods carry the label `app=<name>`:

- `shipment-db`: a Redis database on container port `6379`, published by Service `shipment-db` on port `6379`
- `rate-card`: nginx on port `80`, published by Service `rate-card` on port `80`
- `shipment-api` and `label-printer`: clients

Create two NetworkPolicies in namespace `mb-09`:

1. `default-deny-ingress`: blocks all incoming traffic to every Pod in the namespace. It must not restrict outgoing traffic.
2. `shipment-db-allow-api`: lets Pods labelled `app=shipment-api` connect to the Pods labelled `app=shipment-db` on TCP port `6379`. Nothing else is allowed in by this policy.

Do not change the Deployments, Services or labels.

## Hints

### Hint

A policy with `podSelector: {}`, `policyTypes: [Ingress]` and no `ingress` rules isolates every Pod in its namespace for incoming traffic and allows nothing. The docs page has it under "Default deny all ingress traffic".

### Hint

Policies add up. The second policy selects only the database Pods with `podSelector.matchLabels`, and has one `ingress` rule with a `from` entry (a `podSelector` for the clients) and a `ports` entry, both in the same rule.

### Hint

Test from the clients with a timeout: `kubectl -n mb-09 exec deploy/shipment-api -- nc -z -w 2 shipment-db 6379 && echo open` must print `open`, and the same from `deploy/label-printer` must not. `kubectl -n mb-09 exec deploy/shipment-api -- wget -qO- -T 2 http://rate-card` must time out.

## Checks

- NetworkPolicy default-deny-ingress selects every Pod, has only the policy type Ingress and no rules
- NetworkPolicy shipment-db-allow-api selects app=shipment-db and admits only app=shipment-api on port 6379
- A new Pod labelled app=label-printer cannot connect to shipment-db on port 6379
- A new Pod labelled app=shipment-api gets no answer from http://rate-card
- With default-deny-ingress in place, a new Pod labelled app=shipment-api connects to shipment-db on port 6379

## Solution

```bash
cat > netpol.yaml <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
  namespace: mb-09
spec:
  podSelector: {}
  policyTypes:
  - Ingress
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: shipment-db-allow-api
  namespace: mb-09
spec:
  podSelector:
    matchLabels:
      app: shipment-db
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          app: shipment-api
    ports:
    - protocol: TCP
      port: 6379
EOF
k apply -f netpol.yaml

k -n mb-09 exec deploy/shipment-api -- nc -z -w 2 shipment-db 6379 && echo open      # open
k -n mb-09 exec deploy/label-printer -- nc -z -w 2 shipment-db 6379 || echo blocked  # blocked
k -n mb-09 exec deploy/shipment-api -- wget -qO- -T 2 http://rate-card               # download timed out
```

Why it works: the first policy selects every Pod and names the `Ingress` direction without any rule, so every Pod in the namespace is isolated for incoming traffic and nothing is allowed. The second policy also selects the database Pods and adds exactly one permission: connections from Pods labelled `app=shipment-api` in the same namespace, on TCP 6379. Policies are additive, so that is all the database accepts, while `rate-card` is selected only by the deny policy and accepts nothing. `from` and `ports` sit in the same rule, so both conditions must hold at once. Neither policy lists `Egress`, so outgoing traffic, including DNS lookups of the Service names, is not restricted.
