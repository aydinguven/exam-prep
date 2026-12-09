---
id: xb-13
title: A client is locked out by a NetworkPolicy
domain: troubleshooting
competency: ts-network
host: cp1
minutes: 7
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

In namespace `xb-13`, the Pods of Deployment `frontend` can reach Service `db` on port 80, but the Pods of Deployment `reports` cannot: their requests time out. Both are supposed to have access.

Give the `reports` Pods access to `db`.

- Do not delete the NetworkPolicy `db-access`, and do not open `db` to every Pod: Pods that are neither `frontend` nor `reports` must stay blocked.
- `frontend` must keep working.
- The fix must survive a restart of the `reports` Pods.

## Hints

### Hint

Reproduce it first: `kubectl -n xb-13 exec deploy/reports -- wget -qO- -T 3 http://db` times out, the same from `deploy/frontend` works. The Service and the Pods are fine, so look at `kubectl -n xb-13 get networkpolicy` and `describe` the policy.

### Hint

The policy lets in only Pods that carry a certain label. Compare the labels of both clients: `kubectl -n xb-13 get pods --show-labels`.

### Hint

Two valid fixes: give the `reports` Pods the label the policy asks for, or add a second `from` entry to the policy that selects `app=reports`. For the label, change the Pod template of the Deployment (`spec.template.metadata.labels`), not the running Pod, or the next Pod will come up without it.

## Checks

- Pods of Deployment reports reach Service db, also after the Pod is replaced
- NetworkPolicy db-access still protects db: a Pod without permission stays blocked while reports gets through
- Pods of Deployment frontend still reach Service db, as do the reports Pods

## Solution

```bash
k -n xb-13 exec deploy/reports -- wget -qO- -T 3 http://db      # download timed out
k -n xb-13 describe networkpolicy db-access                      # allows from Pods with access=db
k -n xb-13 get pods --show-labels                                # frontend has access=db, reports does not

# Fix A: put the label on the Pod template of the Deployment
k -n xb-13 patch deployment reports -p '{"spec":{"template":{"metadata":{"labels":{"access":"db"}}}}}'
k -n xb-13 rollout status deployment/reports

k -n xb-13 exec deploy/reports -- wget -qO- -T 3 http://db      # nginx welcome page
```

Fix B, instead of the label: `k -n xb-13 edit networkpolicy db-access` and add a second entry under `from`:

```yaml
  ingress:
    - from:
        - podSelector:
            matchLabels:
              access: db
        - podSelector:
            matchLabels:
              app: reports
      ports:
        - protocol: TCP
          port: 80
```

Why it works: the policy `db-access` selects the `db` Pods and allows incoming traffic only from Pods labelled `access=db`. Everything else is dropped without an error, which is why the client sees a timeout and not "connection refused". `frontend` has the label, `reports` did not. Either the client gets the label (in the Pod template, so that new Pods have it too) or the policy gets a second selector for `app=reports`; entries in the `from` list are alternatives, so either one is enough. Other Pods still match neither selector and stay blocked.
