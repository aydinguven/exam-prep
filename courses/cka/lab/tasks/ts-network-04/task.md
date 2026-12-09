---
id: ts-network-04
title: Requests that time out without an error
domain: troubleshooting
competency: ts-network
host: cp1
minutes: 9
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Network Policies
    url: https://kubernetes.io/docs/concepts/services-networking/network-policies/
  - label: Debug Services
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/
---

## Task

In namespace `ts-network-04`, Pod `frontend` must be able to call Service `backend` on TCP port `80`. Right now the request hangs and times out:

```bash
kubectl -n ts-network-04 exec frontend -- wget -qO- -T 3 http://backend
```

The backend Pods are healthy and the Service has endpoints. Find what stops the traffic and fix it.

Rules:

- NetworkPolicy `backend-allow` must stay in place and keep protecting the backend Pods. Pods other than `frontend` must still be unable to reach `backend`.
- Do not change the labels of any Pod, and do not change the Deployment or the Service.

## Hints

### Hint

"Connection refused" comes back at once and means nothing listens on that port. A request that hangs until the timeout means packets are being dropped on the way, which is how a NetworkPolicy behaves. `kubectl -n ts-network-04 get networkpolicy` lists the policies.

### Hint

`kubectl describe networkpolicy backend-allow` shows which Pods the policy protects (PodSelector) and which Pods it lets in (From PodSelector). Compare the second one with `kubectl get pod frontend --show-labels`.

### Hint

The `from` selector says `role: front-end` but the Pod is labelled `role=frontend`. You may not relabel the Pod, so correct the policy: `kubectl -n ts-network-04 edit networkpolicy backend-allow`.

## Checks

- Pod frontend, still labelled role=frontend, gets an answer from http://backend
- NetworkPolicy backend-allow still protects the app=backend Pods and frontend is let in
- A Pod without the frontend label is still blocked while frontend is let in

## Solution

```bash
k -n ts-network-04 get pods --show-labels            # frontend: role=frontend, backend Pods: app=backend
k -n ts-network-04 get endpointslices                # backend has two addresses, so the Service is fine
k -n ts-network-04 get networkpolicy
k -n ts-network-04 describe networkpolicy backend-allow   # From PodSelector: role=front-end

k -n ts-network-04 edit networkpolicy backend-allow  # change "role: front-end" to "role: frontend"
# or without an editor:
k -n ts-network-04 patch networkpolicy backend-allow --type=json \
  -p='[{"op":"replace","path":"/spec/ingress/0/from/0/podSelector/matchLabels/role","value":"frontend"}]'

k -n ts-network-04 exec frontend -- wget -qO- -T 3 http://backend        # nginx welcome page
k -n ts-network-04 run tmp --rm -it --restart=Never --image=busybox:1.36 -- wget -qO- -T 3 http://backend   # still times out
```

The corrected policy:

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: backend-allow
  namespace: ts-network-04
spec:
  podSelector:
    matchLabels:
      app: backend          # the Pods this policy protects
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          role: frontend    # who may connect (same namespace)
    ports:
    - protocol: TCP
      port: 80
```

Why it works: as soon as a NetworkPolicy selects a Pod for ingress, every incoming connection that no rule allows is dropped silently, so the client sees a timeout and no object reports an error. The rule allowed Pods labelled `role=front-end`; the client carries `role=frontend`, so it matched nothing. Correcting the label in the `from` selector admits exactly that Pod, and every other Pod stays blocked. Policies are additive, so a second policy that allows `role=frontend` to the backend on port 80 would also have worked.
