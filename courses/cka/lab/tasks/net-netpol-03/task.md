---
id: net-netpol-03
title: Restrict outgoing traffic but keep DNS working
domain: networking
competency: net-netpol
host: cp1
minutes: 10
difficulty: 3
kind: build
snapshot: false
docs:
  - label: Network Policies
    url: https://kubernetes.io/docs/concepts/services-networking/network-policies/
  - label: Default deny all egress traffic
    url: https://kubernetes.io/docs/concepts/services-networking/network-policies/#default-deny-all-egress-traffic
---

## Task

Namespace `net-netpol-03` runs two applications, `api` (Pods labelled `app=api`) and `reports` (Pods labelled `app=reports`), each behind a Service of the same name on port `80`. A Pod named `client` with the label `app=client` exists for testing.

Create a NetworkPolicy named `client-egress` in namespace `net-netpol-03` that restricts the **outgoing** traffic of all Pods labelled `app=client`. They may only:

- connect to the Pods labelled `app=api` in the same namespace on TCP port `80`,
- do DNS lookups (UDP and TCP port `53`).

Everything else going out of these Pods must be blocked, including `reports`. The policy must not restrict incoming traffic and must not affect Pods without the label `app=client`.

## Hints

### Hint

The direction is chosen with `policyTypes`. List only `Egress`, or the policy would also isolate the Pods for incoming traffic. Destinations go under `egress`, each rule with `to` and `ports`.

### Hint

Once a Pod is isolated for egress it cannot reach CoreDNS, and a lookup of `api` fails with `bad address` before any connection is tried. Add a second egress rule that lists only ports: UDP 53 and TCP 53.

### Hint

The two rules are separate list items under `egress` (two dashes at that level). If you put the DNS ports into the first rule, the Pods could reach `api` on port 53 and still not reach CoreDNS.

## Checks

- NetworkPolicy client-egress selects app=client and has only the policy type Egress
- A Pod labelled app=client resolves the name api and reaches it on port 80
- A Pod labelled app=client cannot reach reports
- A Pod without that label still reaches reports

## Solution

```bash
cat > netpol.yaml <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: client-egress
  namespace: net-netpol-03
spec:
  podSelector:
    matchLabels:
      app: client
  policyTypes:
  - Egress
  egress:
  - to:
    - podSelector:
        matchLabels:
          app: api
    ports:
    - protocol: TCP
      port: 80
  - ports:
    - protocol: UDP
      port: 53
    - protocol: TCP
      port: 53
EOF
k apply -f netpol.yaml

k -n net-netpol-03 exec client -- wget -qO- -T 3 http://api        # page: DNS and port 80 work
k -n net-netpol-03 exec client -- wget -qO- -T 3 http://reports    # download timed out
k -n net-netpol-03 run tmp --rm -it --restart=Never --image=busybox:1.36 -- \
  wget -qO- -T 3 http://reports                                    # page: other Pods are not affected
```

Why it works: the policy selects only the `app=client` Pods and only the Egress direction, so their incoming traffic and all other Pods stay as they were. Rule 1 allows connections to the `api` Pods on TCP 80. A connection to the Service `api` counts, because the policy is evaluated against the Pod the traffic finally reaches. Rule 2 has no `to`, so it allows port 53 to any destination, which covers CoreDNS. `reports` matches neither rule, so the connection is dropped and `wget` runs into its timeout.
