---
id: xb-03
title: Restrict egress but keep DNS working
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

Namespace `xb-03` runs three Deployments: `client` (Pods labelled `app=client`), `api` (Pods labelled `app=api`, Service `api` on port 80) and `other` (Pods labelled `app=other`, Service `other` on port 80).

Create a NetworkPolicy named `client-egress` in namespace `xb-03` that applies to the Pods labelled `app=client` and restricts their outgoing traffic to:

- Pods labelled `app=api` in the same namespace, TCP port `80`
- DNS: port `53`, both UDP and TCP, to any destination

All other egress from these Pods must be denied. A `client` Pod must still be able to run `wget http://api`. Do not change the existing Deployments or Services and do not restrict incoming traffic.

## Hints

### Hint

`podSelector` at the top of the spec picks the Pods the policy applies to. `policyTypes: [Egress]` together with an `egress` list means: only what is listed may leave. There is no imperative command for NetworkPolicy; copy an example from the docs page and trim it.

### Hint

`wget http://api` first asks the cluster DNS for the address of `api`. If your policy only allows the `api` Pods, the lookup itself is blocked and the request fails with "bad address". DNS needs its own rule.

### Hint

Use two entries under `egress`: one with `to` (a `podSelector` for `app=api`) and `ports` (TCP 80), and one with only `ports` (UDP 53 and TCP 53). An entry without `to` matches every destination. Test with `kubectl -n xb-03 exec deploy/client -- wget -qO- -T 3 http://api` and the same for `http://other`.

## Checks

- NetworkPolicy client-egress selects Pods labelled app=client and has policy type Egress
- The policy allows port 53 over both UDP and TCP
- With the policy in place a Pod labelled app=client reaches http://api by name
- A Pod labelled app=client cannot reach Service other

## Solution

```bash
cat <<'EOF' | k apply -f -
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: client-egress
  namespace: xb-03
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

k -n xb-03 exec deploy/client -- wget -qO- -T 3 http://api     # nginx welcome page
k -n xb-03 exec deploy/client -- wget -qO- -T 3 http://other   # download timed out
```

Why it works: as soon as a policy with type `Egress` selects a Pod, everything that Pod sends is dropped unless a rule allows it. The first rule allows the `api` Pods on TCP 80. Traffic to the Service `api` is covered too, because the Service address is translated to a Pod address before the policy is evaluated. The second rule has no `to`, so it allows port 53 to any destination, which lets the Pod ask CoreDNS for the address of `api`. `other` resolves, but the connection to its Pods matches no rule and times out. `policyTypes` lists only `Egress`, so incoming traffic stays unrestricted.
