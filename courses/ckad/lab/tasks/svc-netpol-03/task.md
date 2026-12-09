---
id: svc-netpol-03
title: Limit what a worker may call, without breaking DNS
domain: networking
competency: svc-netpol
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
  - label: DNS for Services and Pods
    url: https://kubernetes.io/docs/concepts/services-networking/dns-pod-service/
---

## Task

Namespace `svc-netpol-03` runs three applications, each a Deployment whose Pods carry the label `app=<name>`:

- `worker`: a background job runner (busybox, so `nc` and `wget` are available in it).
- `queue`: a Redis database behind Service `queue` on port `6379`.
- `metrics`: an nginx behind Service `metrics` on port `80`.

The worker has been caught calling services it has no business with. Create a NetworkPolicy named `worker-egress` in namespace `svc-netpol-03` that restricts the **outgoing** traffic of all Pods labelled `app=worker`. They may only:

- connect to the Pods labelled `app=queue` on TCP port `6379`,
- do DNS lookups (UDP and TCP port `53`).

Everything else going out of the worker Pods must be blocked, including `metrics`. The worker must still be able to reach the database by its Service name `queue`. The policy must not restrict incoming traffic and must not affect any other Pods.

## Hints

### Hint

The direction is chosen with `policyTypes`. List only `Egress`. If you leave `policyTypes` out, `Ingress` is always added, and the policy would isolate the workers for incoming traffic as well. Destinations go under `egress`, each rule with `to` and `ports`.

### Hint

Once a Pod is isolated for egress it cannot reach the cluster DNS, so the name `queue` no longer resolves and the connection is never even tried. Add a second egress rule that has only `ports`: UDP 53 and TCP 53.

### Hint

The two rules must be separate list items under `egress` (two dashes at that level). If you put the DNS ports into the first rule, the workers may reach `queue` on port 53, and still not the DNS server. Test with `kubectl -n svc-netpol-03 exec deploy/worker -- nc -z -w 2 queue 6379 && echo open`.

## Checks

- NetworkPolicy worker-egress selects the Pods labelled app=worker and has only the policy type Egress
- A new Pod labelled app=worker cannot connect to Service metrics on port 80
- With worker-egress in place, a new Pod labelled app=worker resolves the name queue and connects to it on port 6379

## Solution

```bash
cat > netpol.yaml <<'EOF'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: worker-egress
  namespace: svc-netpol-03
spec:
  podSelector:
    matchLabels:
      app: worker
  policyTypes:
  - Egress
  egress:
  - to:
    - podSelector:
        matchLabels:
          app: queue
    ports:
    - protocol: TCP
      port: 6379
  - ports:
    - protocol: UDP
      port: 53
    - protocol: TCP
      port: 53
EOF
k apply -f netpol.yaml

k -n svc-netpol-03 exec deploy/worker -- nc -z -w 2 queue 6379 && echo open     # open: DNS and 6379 work
k -n svc-netpol-03 exec deploy/worker -- wget -qO- -T 2 http://metrics          # download timed out
k -n svc-netpol-03 run tmp --rm -it --restart=Never --image=busybox:1.36 -- \
  wget -qO- -T 2 http://metrics                                                 # page: other Pods are not affected
```

Why it works: the policy selects only the `app=worker` Pods and only the `Egress` direction, so their incoming traffic and every other Pod stay as they were. Rule 1 allows connections to the queue Pods on TCP 6379. Connecting to the Service `queue` counts, because the Service forwards to a Pod before the policy is evaluated. Rule 2 has no `to`, so it allows port 53 towards any destination, which covers the cluster DNS in `kube-system`. That is what keeps the name `queue` resolvable. `metrics` matches neither rule: its name still resolves, but the connection is dropped and the client runs into its timeout.
