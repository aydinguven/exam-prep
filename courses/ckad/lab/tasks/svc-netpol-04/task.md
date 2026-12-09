---
id: svc-netpol-04
title: Make a workload fit the policies that already exist
domain: networking
competency: svc-netpol
host: cp1
minutes: 8
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Network Policies
    url: https://kubernetes.io/docs/concepts/services-networking/network-policies/
  - label: Labels and Selectors
    url: https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/
  - label: kubectl label
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_label/
---

## Task

Namespace `svc-netpol-04` runs an application in three parts, each a Deployment: `frontend` calls `api` at `http://api:8080`, and `api` keeps its data in the Redis database `db` on port `6379`.

The security team has put three NetworkPolicies into the namespace. They are correct and describe exactly the traffic that is wanted. Since then, `frontend` gets no answer from `api`, and `api` cannot connect to `db`.

Find the cause and fix it so that both connections work, under these rules:

- Do not create, edit, delete or replace any NetworkPolicy.
- Do not change the Services, and do not change or remove any label that is already there.
- The fix must still hold after the Pods have been replaced, for example by `kubectl rollout restart`.
- `frontend` must remain unable to connect to `db`.

The `frontend` and `api` containers have `wget` and `nc` for testing.

## Hints

### Hint

A policy finds Pods only by their labels. `kubectl -n svc-netpol-04 describe networkpolicy` prints, for each policy, which Pods it protects (`PodSelector`) and which sources it lets in (`From`). Put that next to `kubectl -n svc-netpol-04 get pods --show-labels`.

### Hint

The Pods of one application lack a label that two policies rely on: one policy uses it to select those Pods as the destination, the other uses it to admit them as a source. `kubectl get deployments --show-labels` is misleading here: the labels of a Deployment object are not the labels of its Pods.

### Hint

Pods get their labels from `spec.template.metadata.labels` of the Deployment. Add the missing label there with `kubectl -n svc-netpol-04 edit deployment api`. A label that is not part of `spec.selector` may be added to the template at any time; the Deployment then replaces its Pods. Labelling the running Pods with `kubectl label pod` would be lost with the next rollout.

## Checks

- The Pod template of Deployment api carries the label the policies select on, and no NetworkPolicy was added, changed or removed
- The frontend Pods get an answer from http://api:8080
- The api Pods can connect to db on port 6379 and the frontend Pods still cannot (api/frontend)

## Solution

```bash
k -n svc-netpol-04 get networkpolicy
k -n svc-netpol-04 describe networkpolicy     # the policies select role=web, role=backend, role=datastore
k -n svc-netpol-04 get pods --show-labels     # the api Pods have no role label

k -n svc-netpol-04 patch deployment api \
  -p '{"spec":{"template":{"metadata":{"labels":{"role":"backend"}}}}}'
k -n svc-netpol-04 rollout status deployment/api
k -n svc-netpol-04 get pods -l role=backend

k -n svc-netpol-04 exec deploy/frontend -- wget -qO- -T 2 http://api:8080           # api
k -n svc-netpol-04 exec deploy/api -- nc -z -w 2 db 6379 && echo open               # open
k -n svc-netpol-04 exec deploy/frontend -- nc -z -w 2 db 6379 || echo blocked       # blocked
```

Why it works: `default-deny-ingress` isolates every Pod in the namespace, and the two allow policies open the paths `role=web` to `role=backend` on 8080 and `role=backend` to `role=datastore` on 6379. The api Pods had no `role` label at all, because the label was set on the Deployment object and not in its Pod template. So `allow-web-to-backend` selected no Pod, leaving the api Pods with the default deny only, and `allow-backend-to-datastore` did not recognise them as an allowed source. Adding `role: backend` to the Pod template makes the Deployment roll out new Pods that match both policies. The selector `app=api` is untouched, which is why the change is accepted: `spec.selector` of a Deployment can never be changed, but the template may carry extra labels. The frontend Pods are `role=web`, which no rule admits to the database, so that path stays closed.
