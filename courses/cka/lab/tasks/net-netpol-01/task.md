---
id: net-netpol-01
title: Default deny, then allow one application
domain: networking
competency: net-netpol
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Network Policies
    url: https://kubernetes.io/docs/concepts/services-networking/network-policies/
  - label: Declare Network Policy
    url: https://kubernetes.io/docs/tasks/administer-cluster/declare-network-policy/
---

## Task

Namespace `net-netpol-01` runs two web applications, `web` (Pods labelled `app=web`) and `api` (Pods labelled `app=api`), each behind a Service of the same name on port `80`. Two client Pods exist for testing: `frontend` (label `app=frontend`) and `batch` (label `app=batch`). At the moment every Pod can reach every other Pod.

Lock the namespace down:

1. Create a NetworkPolicy named `default-deny-ingress` that blocks all incoming traffic to every Pod in the namespace.
2. Create a NetworkPolicy named `allow-frontend` that lets Pods labelled `app=frontend` in the same namespace connect to the Pods labelled `app=web` on TCP port `80`.

Nothing else may be allowed in. Do not change the Pods, Services or labels.

## Hints

### Hint

There is no `kubectl create networkpolicy`. Copy the example from the Network Policies page in the docs and cut it down. A policy with an empty `podSelector: {}`, `policyTypes: [Ingress]` and no `ingress` rules denies all incoming traffic in its namespace.

### Hint

Policies add up. The second policy selects the `app=web` Pods with its own `podSelector` and lists who may come in under `ingress.from`, with the port under `ingress.ports`.

### Hint

Test both directions with a timeout: `kubectl -n net-netpol-01 exec frontend -- wget -qO- -T 3 http://web` should print a page, the same from `batch` should time out, and `frontend` to `http://api` should time out too.

## Checks

- NetworkPolicy default-deny-ingress exists and isolates Pods for ingress
- NetworkPolicy allow-frontend applies to the Pods labelled app=web
- A Pod labelled app=frontend reaches web on port 80
- A Pod labelled app=batch cannot reach web
- A Pod labelled app=frontend cannot reach api

## Solution

```bash
cat > netpol.yaml <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
  namespace: net-netpol-01
spec:
  podSelector: {}
  policyTypes:
  - Ingress
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-frontend
  namespace: net-netpol-01
spec:
  podSelector:
    matchLabels:
      app: web
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          app: frontend
    ports:
    - protocol: TCP
      port: 80
EOF
k apply -f netpol.yaml

k -n net-netpol-01 exec frontend -- wget -qO- -T 3 http://web     # page
k -n net-netpol-01 exec batch -- wget -qO- -T 3 http://web        # download timed out
k -n net-netpol-01 exec frontend -- wget -qO- -T 3 http://api     # download timed out
```

Why it works: the first policy selects every Pod and names the Ingress direction without any rule, so all Pods become isolated for incoming traffic and nothing is allowed. The second policy also selects the `web` Pods and adds one permission: sources labelled `app=frontend`, on TCP 80. Because policies are additive, the `web` Pods accept exactly that, and the `api` Pods accept nothing. Outgoing traffic is untouched, so the clients can still ask CoreDNS for the Service names.
