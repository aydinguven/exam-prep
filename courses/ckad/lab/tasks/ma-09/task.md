---
id: ma-09
title: Let only labelled Pods reach a backend port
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
  - label: Declare Network Policy
    url: https://kubernetes.io/docs/tasks/administer-cluster/declare-network-policy/
---

## Task

In namespace `ma-09`, Deployment `orders-api` runs a Pod labelled `app=orders-api` that listens on TCP ports `8080` and `9090`. Service `orders-api` exposes both ports. At the moment every Pod can reach both.

Create a NetworkPolicy named `orders-api-ingress` in namespace `ma-09` so that:

- it applies to the Pods labelled `app=orders-api` and to no other Pod
- Pods in namespace `ma-09` that carry the label `access=orders` can connect to TCP port `8080`
- every other incoming connection to the `orders-api` Pods is denied, including port `9090` from Pods that carry the label

Do not change the Deployment, the Service or the existing Pods. The Pods `checkout` (labelled `access=orders`) and `newsletter` (without that label) are there for your own tests.

## Hints

### Hint

A NetworkPolicy names the Pods it protects in `spec.podSelector`. As soon as a Pod is selected by a policy with `policyTypes: [Ingress]`, all incoming traffic that no rule allows is dropped.

### Hint

One `ingress` rule is enough: `from` with a `podSelector` for `access=orders`, and `ports` with protocol `TCP` and port `8080`. A `podSelector` without a `namespaceSelector` means Pods of the policy's own namespace.

### Hint

Test from both Pods: `kubectl -n ma-09 exec checkout -- wget -qO- -T 3 http://orders-api:8080` must answer, the same from `newsletter` must time out, and so must port `9090` from `checkout`.

## Checks

- NetworkPolicy orders-api-ingress selects the Pods labelled app=orders-api
- A Pod labelled access=orders reaches orders-api on port 8080 and a Pod without that label does not
- A Pod labelled access=orders cannot reach orders-api on port 9090

## Solution

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: orders-api-ingress
  namespace: ma-09
spec:
  podSelector:
    matchLabels:
      app: orders-api
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          access: orders
    ports:
    - protocol: TCP
      port: 8080
```

```bash
k apply -f netpol.yaml
k -n ma-09 exec checkout -- wget -qO- -T 3 http://orders-api:8080      # orders-ok
k -n ma-09 exec newsletter -- wget -qO- -T 3 http://orders-api:8080    # download timed out
k -n ma-09 exec checkout -- wget -qO- -T 3 http://orders-api:9090      # download timed out
```

Why it works: without any policy a Pod accepts every connection. A policy that selects a Pod and lists `Ingress` in `policyTypes` switches that Pod to "deny unless allowed" for incoming traffic. The single rule allows a connection only when both parts match: the source is a Pod with `access=orders` in the same namespace (a `podSelector` alone never reaches into other namespaces) and the destination port is TCP 8080. Port 9090 appears in no rule, so it is closed for everyone. The policy filters by the Pod's port, so it holds whether the client uses the Service or the Pod IP.
