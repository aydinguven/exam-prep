---
id: svc-netpol-05
title: Let clients from one other namespace in
domain: networking
competency: svc-netpol
host: cp1
minutes: 9
difficulty: 3
kind: build
snapshot: false
docs:
  - label: Network Policies
    url: https://kubernetes.io/docs/concepts/services-networking/network-policies/
  - label: Behavior of to and from selectors
    url: https://kubernetes.io/docs/concepts/services-networking/network-policies/#behavior-of-to-and-from-selectors
---

## Task

Namespace `svc-netpol-05` runs the Deployment `api`: nginx on container port `80`, Pods labelled `app=api`, behind the Service `api` on port `80`. At the moment any Pod in the cluster can call it.

Two other namespaces exist:

- `svc-netpol-05-partners`, which carries the label `team=partners`
- `svc-netpol-05-guests`, which carries the label `team=guests`

Create a NetworkPolicy named `api-from-partners` in namespace `svc-netpol-05` so that the Pods labelled `app=api` accept connections on TCP port `80` **only** from Pods that are labelled `role=client` **and** run in a namespace labelled `team=partners`.

No other Pod may reach the `api` Pods: not other Pods in `svc-netpol-05-partners`, not Pods in `svc-netpol-05-guests`, and not Pods in `svc-netpol-05` itself. Do not change the labels of the namespaces.

## Hints

### Hint

Sources in another namespace are chosen with a `namespaceSelector`, which matches the labels of namespaces. Look at them with `kubectl get namespaces --show-labels`.

### Hint

Under `from`, every list item that starts with a dash is one alternative. "This kind of Pod **in** that kind of namespace" is one item that holds both a `namespaceSelector` and a `podSelector`.

### Hint

Write `- namespaceSelector:` with a dash and put `podSelector:` below it at the same indentation without a dash. With a dash before `podSelector` you get two items: every Pod in the partner namespaces, or every `role=client` Pod in `svc-netpol-05`. `kubectl -n svc-netpol-05 describe networkpolicy api-from-partners` prints the rule in words.

## Checks

- NetworkPolicy api-from-partners selects the Pods labelled app=api and has the policy type Ingress
- A new Pod labelled role=client in svc-netpol-05-partners reaches http://api.svc-netpol-05
- A new Pod labelled role=batch in svc-netpol-05-partners gets no answer
- A new Pod labelled role=client in svc-netpol-05-guests gets no answer
- A new Pod labelled role=client in svc-netpol-05 gets no answer

## Solution

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: api-from-partners
  namespace: svc-netpol-05
spec:
  podSelector:
    matchLabels:
      app: api
  policyTypes:
  - Ingress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          team: partners
      podSelector:
        matchLabels:
          role: client
    ports:
    - protocol: TCP
      port: 80
```

```bash
k apply -f api-from-partners.yaml
k -n svc-netpol-05 describe networkpolicy api-from-partners
k -n svc-netpol-05-partners run t --rm -it --restart=Never --image=busybox:1.36 --labels=role=client -- wget -qO- -T 2 http://api.svc-netpol-05
```

Why it works: as soon as a policy selects the `api` Pods for ingress, everything that no rule allows is dropped. The single item under `from` has two selectors, and both must match: the namespace must carry `team=partners` and the Pod `role=client`. A `podSelector` without a `namespaceSelector` would only look in the policy's own namespace. The policy says nothing about egress, so the clients can still resolve the Service name through DNS.
