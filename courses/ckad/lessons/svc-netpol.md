---
id: svc-netpol
title: NetworkPolicies, allow lists for Pod traffic
domain: networking
competency: svc-netpol
order: 1
minutes: 25
---

## The idea

Out of the box, every Pod can connect to every other Pod in the cluster, in any namespace. A **NetworkPolicy** narrows that down. It is a namespaced object that picks a group of Pods by label and lists which connections they may receive (**ingress**) or open (**egress**). The network plugin enforces it; the lab uses Calico.

Three rules explain everything else:

1. **Not selected means open.** A Pod that no policy selects accepts and sends everything.
2. **Selected means isolated, per direction.** Once any policy selects a Pod and names `Ingress` in `policyTypes`, the Pod accepts only what a policy allows. `Egress` works the same way, independently.
3. **Policies only allow, and they add up.** There are no deny rules and no order. If three policies select a Pod, the union of their rules applies.

Replies to an allowed connection always pass, so you only describe who may open it. A connection from A to B needs A's egress and B's ingress to permit it.

## Write a policy

There is no `kubectl create networkpolicy`. In the exam, open the Network Policies page (search the docs for "network policies"), copy the example under "The NetworkPolicy resource" into a file and delete what the task does not need. `kubectl explain networkpolicy.spec.ingress.from` lists the fields.

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: orders-ingress
  namespace: shop
spec:
  podSelector:               # the Pods this policy protects
    matchLabels:
      app: orders
  policyTypes:
  - Ingress
  ingress:
  - from:                    # who may connect; the items are OR
    - podSelector:           # item 1: Pods in this namespace
        matchLabels:
          app: cart
    - namespaceSelector:     # item 2: two selectors in one item are AND
        matchLabels:
          kubernetes.io/metadata.name: monitoring
      podSelector:
        matchLabels:
          app: prometheus
    - ipBlock:               # item 3: addresses outside the cluster
        cidr: 192.168.50.0/24
        except:              # optional: part of the range that stays shut out
        - 192.168.50.128/25
    ports:                   # on which ports of the Pod
    - protocol: TCP
      port: 8080
```

- `spec.podSelector` chooses the protected Pods. `{}` means every Pod in the namespace.
- Under `from` or `to`, a `podSelector` alone matches Pods in the policy's own namespace, and a `namespaceSelector` alone matches all Pods in the matching namespaces. Every namespace automatically has the label `kubernetes.io/metadata.name: <its name>`, so you can select one by name.
- Every selector takes `matchExpressions` in place of, or next to, `matchLabels`. One item can then name two namespaces: `namespaceSelector: {matchExpressions: [{key: kubernetes.io/metadata.name, operator: In, values: [shop, billing]}]}`. The operators are `In`, `NotIn`, `Exists` and `DoesNotExist`.
- `ports` are the Pod's ports (a Service's `targetPort`), not the Service port. No `ports` means all ports; no `from` means all sources.

## AND versus OR

Item 2 has no dash before `podSelector`, so both selectors must match: Pods labelled `app=prometheus` **and** running in namespace `monitoring`. Add a dash (`- podSelector:`) and it turns into two items: every Pod in `monitoring`, **or** any `app=prometheus` Pod in `shop`. That is far more open. `kubectl describe networkpolicy orders-ingress` prints the rules in words.

## Default deny

Select every Pod, name the direction, write no rules:

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
  namespace: shop
spec:
  podSelector: {}
  policyTypes:
  - Ingress
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-egress
  namespace: shop
spec:
  podSelector: {}
  policyTypes:
  - Egress
```

Each wanted path then gets its own allow policy. Policies add up, so the deny stays in place.

## Egress and DNS

A Pod isolated for egress cannot reach the cluster DNS either, so `http://orders` fails with `bad address` before a connection is even tried. Allow port 53 in a second rule:

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: cart-egress
  namespace: shop
spec:
  podSelector:
    matchLabels:
      app: cart
  policyTypes:
  - Egress
  egress:
  - to:                      # rule 1: the orders Pods
    - podSelector:
        matchLabels:
          app: orders
    ports:
    - protocol: TCP
      port: 8080
  - ports:                   # rule 2: DNS, to any destination
    - protocol: UDP
      port: 53
    - protocol: TCP
      port: 53
```

The rules are separate items under `egress`. Put the DNS ports into rule 1 and the Pod may reach `orders` on port 53, but not the DNS server.

## Test with a client Pod

```bash
kubectl -n shop run t --rm -it --restart=Never --image=busybox:1.36 \
  --labels=app=cart -- wget -qO- -T 2 http://orders:8080
```

`--labels` gives the test Pod the identity the policy looks for. Always set a timeout (`wget -T 2`, `nc -z -w 2 host port`): blocked packets are dropped silently, and without a timeout the command hangs.

| Result | Meaning |
|---|---|
| The page | Allowed |
| `download timed out` | Blocked by a policy |
| `bad address` | DNS is blocked: the egress policy lacks port 53 |
| `connection refused` | Not a policy: nothing listens on that port |

## When the policies already exist

A typical exam task: the policies exist and must not be changed, and a Pod has to fit them. Read which labels the policies select, compare with the Pod, add what is missing.

```bash
kubectl -n shop describe networkpolicy            # PodSelector and From lines
kubectl -n shop get pods --show-labels
kubectl -n shop label pod cart app=cart           # a single Pod
kubectl -n shop patch deployment cart \
  -p '{"spec":{"template":{"metadata":{"labels":{"tier":"backend"}}}}}'
```

For a Deployment, the label belongs in the Pod template (`spec.template.metadata.labels`), or the next rollout loses it. `kubectl label deployment` labels only the Deployment object, not its Pods. `spec.selector` cannot be changed, but extra labels in the template are fine.

## Exam traps

- A policy in the wrong namespace, or whose `podSelector` matches no Pod, does nothing and reports no error.
- A stray dash under `from` turns AND into OR.
- Leaving out `policyTypes` always adds `Ingress`. An egress-only policy must say `policyTypes: [Egress]`.
- An egress policy without a DNS rule breaks every name lookup.
- `ingress: [{}]` (one empty rule) allows everything. No `ingress` at all allows nothing.
- Never "fix" a labelling task by editing the policies.

## Find it in the docs

- [Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/): the example to copy, [default policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/#default-policies), [AND versus OR](https://kubernetes.io/docs/concepts/services-networking/network-policies/#behavior-of-to-and-from-selectors)
- [Declare Network Policy](https://kubernetes.io/docs/tasks/administer-cluster/declare-network-policy/): a walkthrough with a test Pod
- [Labels and Selectors](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/)

## Try it

```bash
kubectl create namespace try-netpol
kubectl -n try-netpol create deployment web --image=nginx:1.27
kubectl -n try-netpol expose deployment web --port=80
kubectl -n try-netpol run t1 --rm -it --restart=Never --image=busybox:1.36 \
  -- wget -qO- -T 2 http://web                      # page

cat <<'EOF' | kubectl apply -f -
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: web-allow-friends
  namespace: try-netpol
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
          friend: "yes"
EOF

kubectl -n try-netpol run t2 --rm -it --restart=Never --image=busybox:1.36 \
  -- wget -qO- -T 2 http://web                      # download timed out
kubectl -n try-netpol run t3 --rm -it --restart=Never --image=busybox:1.36 \
  --labels=friend=yes -- wget -qO- -T 2 http://web  # page
kubectl delete namespace try-netpol
```
