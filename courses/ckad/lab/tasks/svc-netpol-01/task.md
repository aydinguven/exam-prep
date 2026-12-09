---
id: svc-netpol-01
title: Let one kind of client reach the backend
domain: networking
competency: svc-netpol
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Network Policies
    url: https://kubernetes.io/docs/concepts/services-networking/network-policies/
  - label: The NetworkPolicy resource (example to copy)
    url: https://kubernetes.io/docs/concepts/services-networking/network-policies/#networkpolicy-resource
---

## Task

In namespace `svc-netpol-01`, Deployment `catalog` (Pods labelled `app=catalog`) serves a product list through Service `catalog` on port `80`. Two client Pods exist: `checkout` with the label `role=checkout` and `crawler` with the label `role=crawler`. At the moment both can read the catalog.

Create one NetworkPolicy named `catalog-allow-checkout` in that namespace so that the `app=catalog` Pods accept incoming connections only from Pods labelled `role=checkout`, and only on TCP port `80`.

Do not change the Pods, their labels or the Service.

## Hints

### Hint

There is no `kubectl create networkpolicy`. Open the Network Policies page in the docs, copy the example under "The NetworkPolicy resource" into a file and delete what this task does not need: the `egress` part, the `ipBlock` and the `namespaceSelector`.

### Hint

Two selectors do different jobs. `spec.podSelector` names the Pods the policy protects, here the catalog. `spec.ingress[].from[].podSelector` names who may connect to them. The port goes under `ports` in the same ingress rule.

### Hint

Test both clients with a timeout, or the blocked one hangs: `kubectl -n svc-netpol-01 exec checkout -- wget -qO- -T 2 http://catalog` must print a page, the same command with `exec crawler` must end in `download timed out`.

## Checks

- NetworkPolicy catalog-allow-checkout selects the Pods labelled app=catalog and opens only port 80
- A new Pod labelled role=crawler gets no answer from http://catalog
- With the policy in place, a new Pod labelled role=checkout still reaches http://catalog

## Solution

```bash
cat > netpol.yaml <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: catalog-allow-checkout
  namespace: svc-netpol-01
spec:
  podSelector:
    matchLabels:
      app: catalog
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          role: checkout
    ports:
    - protocol: TCP
      port: 80
EOF
k apply -f netpol.yaml
k -n svc-netpol-01 describe networkpolicy catalog-allow-checkout

k -n svc-netpol-01 exec checkout -- wget -qO- -T 2 http://catalog    # page
k -n svc-netpol-01 exec crawler -- wget -qO- -T 2 http://catalog     # download timed out
```

Why it works: before the policy existed, no policy selected the catalog Pods, so they accepted everything. The new policy selects them and names the `Ingress` direction, which isolates them for incoming traffic: from now on they accept only what a rule allows. The single rule allows sources labelled `role=checkout` on TCP 80. The `crawler` Pod matches no rule, so its packets are dropped and `wget` runs into its timeout. The clients themselves are not selected by any policy, so their outgoing traffic, including the DNS lookup of `catalog`, is untouched.
