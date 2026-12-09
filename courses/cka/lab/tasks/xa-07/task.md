---
id: xa-07
title: Lock down a namespace and open one path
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
---

## Task

Namespace `xa-07` contains a database (Deployment and Service `db`, Pods labelled `app=db`, port 80) and two client Pods: `api` (label `app=api`) and `web` (label `app=web`). At the moment every Pod in the cluster can reach the database.

1. Create a NetworkPolicy named `default-deny` in `xa-07` that blocks all incoming traffic to every Pod in the namespace. It must not restrict outgoing traffic.
2. Create a NetworkPolicy named `db-allow-api` in `xa-07` that allows incoming traffic to the `app=db` Pods on TCP port 80, only from Pods labelled `app=api` in the same namespace.

Afterwards `api` must still reach `db`, while `web` and Pods from other namespaces must not.

## Hints

### Hint

There is no imperative command for NetworkPolicies. Copy the example from the Network Policies page in the docs and cut it down. The page also has a ready-made "default deny all ingress traffic" example.

### Hint

An empty `podSelector: {}` selects every Pod in the namespace. A policy with `policyTypes: [Ingress]` and no `ingress` rules allows nothing in. Leave `Egress` out of `policyTypes`, or the Pods lose DNS and all outgoing connections.

### Hint

In the second policy `spec.podSelector` chooses the Pods being protected (`app=db`) and `ingress[].from[].podSelector` chooses who may connect (`app=api`). A `podSelector` on its own under `from` only matches Pods in the policy's own namespace. Test with `kubectl -n xa-07 exec api -- wget -qO- -T 2 db` and the same from `web`.

## Checks

- NetworkPolicy default-deny selects all Pods and allows no ingress
- NetworkPolicy db-allow-api protects app=db and allows app=api on TCP port 80
- A Pod labelled app=api in xa-07 reaches db while a Pod labelled app=web is blocked
- A Pod labelled app=api in namespace default is blocked

## Solution

```bash
cat <<'EOF' | k apply -f -
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny
  namespace: xa-07
spec:
  podSelector: {}
  policyTypes:
    - Ingress
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: db-allow-api
  namespace: xa-07
spec:
  podSelector:
    matchLabels:
      app: db
  policyTypes:
    - Ingress
  ingress:
    - from:
        - podSelector:
            matchLabels:
              app: api
      ports:
        - protocol: TCP
          port: 80
EOF

k -n xa-07 exec api -- wget -qO- -T 2 db      # db-ok
k -n xa-07 exec web -- wget -qO- -T 2 db      # wget: download timed out
```

Why it works: a Pod accepts everything until at least one NetworkPolicy selects it. From then on only traffic that some policy explicitly allows gets in. `default-deny` selects all Pods and allows nothing, so the whole namespace is closed for incoming connections. Policies add up, so `db-allow-api` opens exactly one path on top of that: to `app=db`, on TCP 80, from `app=api`. Because the `from` entry has only a `podSelector` and no `namespaceSelector`, it matches Pods in `xa-07` only, so an `app=api` Pod in another namespace stays blocked. Neither policy lists `Egress`, so outgoing traffic, DNS included, is untouched.
