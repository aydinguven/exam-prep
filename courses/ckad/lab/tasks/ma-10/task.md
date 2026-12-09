---
id: ma-10
title: Run a Deployment under its own ServiceAccount
domain: environment
competency: env-sa
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Configure service accounts for Pods
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-service-account/
  - label: Using RBAC authorization
    url: https://kubernetes.io/docs/reference/access-authn-authz/rbac/
---

## Task

In namespace `ma-10`, Deployment `restock` runs 2 replicas under the `default` ServiceAccount. Its application needs to read Pods and ConfigMaps of its own namespace through the Kubernetes API.

1. Create a ServiceAccount named `restock-bot`.
2. Create a Role named `restock-reader` that allows the verbs `get`, `list` and `watch` on the resources `pods` and `configmaps`, and nothing else.
3. Create a RoleBinding named `restock-reader-binding` that grants Role `restock-reader` to ServiceAccount `restock-bot`.
4. Make Deployment `restock` run its Pods under ServiceAccount `restock-bot`. Both replicas must be ready afterwards.

## Hints

### Hint

All three objects have an imperative command: `kubectl create serviceaccount`, `kubectl create role` with `--verb` and `--resource`, and `kubectl create rolebinding` with `--role` and `--serviceaccount=<namespace>:<name>`.

### Hint

The ServiceAccount of a Pod is `spec.serviceAccountName`, for a Deployment under `spec.template.spec`. `kubectl set serviceaccount deployment <name> <serviceaccount>` sets it without an editor.

### Hint

Test the permissions as the ServiceAccount: `kubectl -n ma-10 auth can-i list pods --as=system:serviceaccount:ma-10:restock-bot` must say `yes`, the same with `delete pods` must say `no`.

## Checks

- ServiceAccount restock-bot exists in ma-10
- RoleBinding restock-reader-binding binds Role restock-reader to ServiceAccount restock-bot
- restock-bot can get, list and watch Pods and ConfigMaps but cannot delete them or read Secrets
- Both replicas of Deployment restock are ready and run under ServiceAccount restock-bot

## Solution

```bash
k -n ma-10 create serviceaccount restock-bot
k -n ma-10 create role restock-reader --verb=get,list,watch --resource=pods,configmaps
k -n ma-10 create rolebinding restock-reader-binding --role=restock-reader --serviceaccount=ma-10:restock-bot
k -n ma-10 set serviceaccount deployment restock restock-bot
k -n ma-10 rollout status deployment/restock

k -n ma-10 auth can-i list configmaps --as=system:serviceaccount:ma-10:restock-bot   # yes
k -n ma-10 auth can-i delete pods --as=system:serviceaccount:ma-10:restock-bot       # no
k -n ma-10 get pods -o custom-columns=NAME:.metadata.name,SA:.spec.serviceAccountName
```

Why it works: a ServiceAccount is the identity a Pod uses towards the API server; its token is mounted into the Pod automatically. On its own it may do almost nothing. A Role lists allowed verbs on resources inside one namespace, and a RoleBinding gives that Role to a subject, here the ServiceAccount, written as `<namespace>:<name>`. `serviceAccountName` is part of the Pod template and cannot be changed on a running Pod, so setting it on the Deployment starts a rollout and the new Pods come up with the token of `restock-bot`.
