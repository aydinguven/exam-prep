---
id: net-netpol-02
title: Allow one port from labelled namespaces only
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
  - label: Behavior of to and from selectors
    url: https://kubernetes.io/docs/concepts/services-networking/network-policies/#behavior-of-to-and-from-selectors
---

## Task

Namespace `net-netpol-02` runs the Pods labelled `app=api`. They serve the application on TCP port `80` and an admin page on TCP port `8080`. Service `api` exposes both ports.

Two more namespaces exist: `net-netpol-02-trusted`, which carries the label `zone=trusted`, and `net-netpol-02-guest`, which does not. Each of the three namespaces has a Pod named `tester` you can use.

Create a NetworkPolicy named `api-from-trusted` in namespace `net-netpol-02` so that the `app=api` Pods:

- accept connections on TCP port `80` from all Pods in namespaces labelled `zone=trusted`,
- accept no other incoming connections: not on port `8080`, not from other namespaces, and not from Pods in `net-netpol-02` itself.

Do not change any labels.

## Hints

### Hint

A policy lives in the namespace of the Pods it protects. Who may connect is described under `ingress.from`. To admit whole namespaces, use a `namespaceSelector` there. Check the labels first: `kubectl get ns --show-labels`.

### Hint

A `podSelector` under `from` would only match Pods in the policy's own namespace, which is not wanted here. One `from` entry with only a `namespaceSelector` means "all Pods in those namespaces". Put `ports` in the same rule to limit it to TCP 80.

### Hint

Test from each namespace with the full name and a timeout: `kubectl -n net-netpol-02-trusted exec tester -- wget -qO- -T 3 http://api.net-netpol-02:80`. Try port 8080 and the other two namespaces as well.

## Checks

- NetworkPolicy api-from-trusted applies to the Pods labelled app=api
- A Pod in namespace net-netpol-02-trusted reaches api on port 80
- A Pod in namespace net-netpol-02-trusted cannot reach api on port 8080
- A Pod in namespace net-netpol-02-guest cannot reach api on port 80
- A Pod in namespace net-netpol-02 itself cannot reach api on port 80

## Solution

```bash
k get ns --show-labels | grep net-netpol-02

cat > netpol.yaml <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: api-from-trusted
  namespace: net-netpol-02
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
          zone: trusted
    ports:
    - protocol: TCP
      port: 80
EOF
k apply -f netpol.yaml

k -n net-netpol-02-trusted exec tester -- wget -qO- -T 3 http://api.net-netpol-02:80     # page
k -n net-netpol-02-trusted exec tester -- wget -qO- -T 3 http://api.net-netpol-02:8080   # timed out
k -n net-netpol-02-guest exec tester -- wget -qO- -T 3 http://api.net-netpol-02:80       # timed out
k -n net-netpol-02 exec tester -- wget -qO- -T 3 http://api.net-netpol-02:80             # timed out
```

Why it works: as soon as a policy selects the `api` Pods for Ingress, they only accept what a rule allows. The single rule combines a source (`from`) and a port list, and both must match: the client must run in a namespace labelled `zone=trusted` and must connect to TCP 80. Port 8080 is in no rule, so it is closed for everyone. The Pods in `net-netpol-02` are not allowed either, because their namespace does not have the label. Being in the same namespace gives no special rights.
