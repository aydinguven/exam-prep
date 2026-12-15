---
id: net-netpol
title: Define and enforce Network Policies
domain: networking
competency: net-netpol
order: 4
minutes: 30
---

## The idea

By default every Pod accepts connections from everywhere and may connect to everything. A **NetworkPolicy** is a firewall rule set for Pods, written with labels instead of IP addresses. The network plugin enforces it (Calico in the lab). With a plugin that does not support policies, the objects are stored and silently do nothing.

Four rules explain all behaviour:

1. A Pod is **isolated for a direction** (ingress = incoming, egress = outgoing) as soon as at least one policy selects it and lists that direction in `policyTypes`.
2. An isolated Pod may only have the connections that some policy allows. Policies only allow. There is no "deny" rule.
3. Policies add up. If two policies select a Pod, the union of their rules applies.
4. Replies to an allowed connection are always allowed. You only describe who may open the connection.

A connection from Pod A to Pod B needs A's egress and B's ingress to permit it. Policies are namespaced and select Pods in their own namespace only.

## Default deny

An empty `podSelector` selects every Pod in the namespace. No rules means nothing is allowed.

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
```

For both directions list `Ingress` and `Egress`. There is no kubectl command that generates policies. Copy an example from the docs page and edit it.

## Allow rules

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-to-web
  namespace: shop
spec:
  podSelector:              # the Pods this policy protects
    matchLabels:
      app: web
  policyTypes:
  - Ingress
  ingress:
  - from:                   # who may connect ...
    - podSelector:          # entry 1: Pods in this namespace
        matchLabels:
          app: frontend
    - namespaceSelector:    # entry 2: all Pods in labelled namespaces
        matchLabels:
          team: ops
    - ipBlock:              # entry 3: addresses outside the cluster
        cidr: 10.20.0.0/16
        except:
        - 10.20.5.0/24
    ports:                  # ... and on which ports
    - protocol: TCP
      port: 80
```

Three kinds of peer exist:

- `podSelector`: Pods in the policy's own namespace.
- `namespaceSelector`: all Pods in the matching namespaces. Every namespace carries the label `kubernetes.io/metadata.name: <name>`, so you can select one by name.
- `ipBlock`: a CIDR range, meant for addresses outside the cluster. `except` under it lists parts of the range that stay shut out.
- A selector can use `matchExpressions` in place of `matchLabels`, which lets one entry name several namespaces: `namespaceSelector: {matchExpressions: [{key: kubernetes.io/metadata.name, operator: In, values: [shop, billing]}]}`.
- A port entry covers a range when it has `endPort` next to `port`: `port: 8000` with `endPort: 8099`. Both must be numbers.

Leaving out `ports` allows all ports. Leaving out `from` allows all sources on the listed ports.

## AND versus OR

This is the most common mistake. Each `-` under `from` or `to` is a separate entry, and entries are **OR**. Two selectors inside one entry are **AND**.

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: and-example
  namespace: shop
spec:
  podSelector:
    matchLabels:
      app: db
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:        # one entry: Pods labelled app=api
        matchLabels:            # AND living in a team=ops namespace
          team: ops
      podSelector:
        matchLabels:
          app: api
```

Put a `-` before `podSelector` and it becomes: any Pod in a `team=ops` namespace, OR Pods labelled `app=api` in this namespace. That is far more open.

## Egress and DNS

Once a Pod is isolated for egress it cannot reach CoreDNS either, so every name lookup fails. Always add a DNS rule:

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: client-egress
  namespace: shop
spec:
  podSelector:
    matchLabels:
      app: client
  policyTypes:
  - Egress
  egress:
  - to:                     # rule 1: the API Pods on TCP 80
    - podSelector:
        matchLabels:
          app: api
    ports:
    - protocol: TCP
      port: 80
  - ports:                  # rule 2: DNS, to anywhere
    - protocol: UDP
      port: 53
    - protocol: TCP
      port: 53
```

Each `-` under `egress` is its own rule, and rules are OR. A tighter DNS rule adds a `to` with `namespaceSelector` `kubernetes.io/metadata.name: kube-system` and `podSelector` `k8s-app: kube-dns` in the same entry.

Policies match Pods, not Services. The `port` is the Pod's port (the Service's `targetPort`).

## Test

```bash
kubectl -n shop describe networkpolicy allow-to-web     # readable summary

# Allowed client
kubectl -n shop run t1 --rm -it --restart=Never --image=busybox:1.36 \
  --labels=app=frontend -- wget -qO- -T 3 http://web

# Denied client: expect "download timed out"
kubectl -n shop run t2 --rm -it --restart=Never --image=busybox:1.36 \
  --labels=app=other -- wget -qO- -T 3 http://web
```

| Symptom | Cause |
|---|---|
| Everything is still open | `podSelector` matches no Pod, or the policy is in the wrong namespace |
| Allowed client times out | Label typo, wrong port, or the client's own egress policy |
| `bad address` | Egress policy without a DNS rule |
| Other namespace still blocked | The namespace lacks the label the selector asks for |

## Exam traps

- `policyTypes: [Egress]` with no rules blocks all outgoing traffic, DNS included.
- An accidental `-` turns AND into OR.
- Selecting a namespace by a label it does not have. Check with `kubectl get ns --show-labels`.
- `ingress: [{}]` (one empty rule) means allow all, the opposite of no rules.
- Testing a "deny" without a timeout and waiting forever.

## Find it in the docs

- [Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)
- [Declare Network Policy](https://kubernetes.io/docs/tasks/administer-cluster/declare-network-policy/)

## Try it

```bash
kubectl create namespace try-np
kubectl -n try-np create deployment web --image=nginx:1.27
kubectl -n try-np expose deployment web --port=80
kubectl -n try-np run t --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://web
```

Apply the default-deny example above with `namespace: try-np`, run the last command again and watch it time out. Then clean up with `kubectl delete namespace try-np` and do the tasks.
