---
id: svc-netpol-02
title: Deny everything in a namespace, then open one path
domain: networking
competency: svc-netpol
host: cp1
minutes: 9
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

Namespace `svc-netpol-02` runs three applications, each a Deployment whose Pods carry the label `app=<name>`:

- `inventory`: nginx listening on container port `80`. Service `inventory` publishes it on port `8080`.
- `pricing`: nginx listening on container port `80`. Service `pricing` publishes it on port `80`.
- `gateway`: the client that calls the other two.

At the moment every Pod can reach every other Pod. Lock the namespace down:

1. Create a NetworkPolicy named `default-deny-ingress` that blocks all incoming traffic to every Pod in the namespace. It must not restrict outgoing traffic.
2. Create a NetworkPolicy named `inventory-allow-gateway` that lets Pods labelled `app=gateway` in the same namespace connect to the Pods labelled `app=inventory` on TCP port `80`, the port their containers listen on.

Nothing else may be allowed in: `gateway` must no longer reach `pricing`, and other Pods must not reach `inventory`. Do not change the Deployments, Services or labels.

## Hints

### Hint

A policy with `podSelector: {}` selects every Pod in its namespace. With `policyTypes: [Ingress]` and no `ingress` rules at all, it isolates them for incoming traffic and allows nothing. The docs page has this manifest ready to copy under "Default deny all ingress traffic".

### Hint

Policies add up. Leave the deny policy as it is and write a second one that selects only the `app=inventory` Pods and lists the allowed source under `ingress.from` and the port under `ingress.ports`.

### Hint

A policy is enforced at the Pod, after the Service has forwarded the connection. The port in the policy is therefore the container port `80`, although clients keep using `http://inventory:8080`. Test with `kubectl -n svc-netpol-02 exec deploy/gateway -- wget -qO- -T 2 http://inventory:8080` (page) and `http://pricing` (timeout).

## Checks

- NetworkPolicy default-deny-ingress selects every Pod, has only the policy type Ingress and no rules
- NetworkPolicy inventory-allow-gateway selects the Pods labelled app=inventory
- A new Pod labelled app=gateway gets no answer from http://pricing
- A new Pod that is not labelled app=gateway gets no answer from http://inventory:8080
- With default-deny-ingress in place, a new Pod labelled app=gateway still reaches http://inventory:8080

## Solution

```bash
cat > netpol.yaml <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
  namespace: svc-netpol-02
spec:
  podSelector: {}
  policyTypes:
  - Ingress
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: inventory-allow-gateway
  namespace: svc-netpol-02
spec:
  podSelector:
    matchLabels:
      app: inventory
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          app: gateway
    ports:
    - protocol: TCP
      port: 80
EOF
k apply -f netpol.yaml

k -n svc-netpol-02 exec deploy/gateway -- wget -qO- -T 2 http://inventory:8080    # page
k -n svc-netpol-02 exec deploy/gateway -- wget -qO- -T 2 http://pricing           # download timed out
k -n svc-netpol-02 run tmp --rm -it --restart=Never --image=busybox:1.36 -- \
  wget -qO- -T 2 http://inventory:8080                                            # download timed out
```

Why it works: the first policy selects every Pod and names the `Ingress` direction without a single rule, so all Pods in the namespace are isolated for incoming traffic and nothing is allowed. The second policy selects the inventory Pods as well and adds one permission. Policies are additive, so the inventory Pods accept exactly that: sources labelled `app=gateway`, on TCP 80. The pricing Pods are selected only by the deny policy and accept nothing. The policy port is `80` and not `8080`, because the Service rewrites the destination to the Pod's port before the policy is evaluated. Outgoing traffic is not restricted by either policy, which is why the clients can still resolve the Service names.
