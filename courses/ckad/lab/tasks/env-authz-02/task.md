---
id: env-authz-02
title: An application is forbidden to list Deployments
domain: environment
competency: env-authz
host: cp1
minutes: 8
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Using RBAC authorization
    url: https://kubernetes.io/docs/reference/access-authn-authz/rbac/
  - label: kubectl auth can-i
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_auth/kubectl_auth_can-i/
---

## Task

In namespace `env-authz-02` the Deployment `release-watcher` runs an application that asks the Kubernetes API for the Deployments of its own namespace every 10 seconds. It runs as the ServiceAccount `release-watcher`. Its log shows the same line again and again:

```
Error from server (Forbidden): deployments.apps is forbidden: User "system:serviceaccount:env-authz-02:release-watcher" cannot list resource "deployments" in API group "apps" in the namespace "env-authz-02"
```

A colleague created the Role `deployment-reader` and the RoleBinding `release-watcher-binding` so that the ServiceAccount can `get`, `list` and `watch` Deployments in this namespace. Something in them is wrong.

Find the mistake and fix it. When you finish, the RoleBinding `release-watcher-binding` must still grant the Role `deployment-reader` to the ServiceAccount `release-watcher`, and the ServiceAccount must have no other rights. Do not change the Deployment.

## Hints

### Hint

Reproduce it without the application: `kubectl auth can-i list deployments -n env-authz-02 --as=system:serviceaccount:env-authz-02:release-watcher`. Then read the three pieces: the ServiceAccount named in the Pod, the RoleBinding (`kubectl -n env-authz-02 describe rolebinding release-watcher-binding`) and the Role.

### Hint

The binding is fine: it names the right Role and the right ServiceAccount. Read the error message again. It says in which API group the application was refused. Compare that with `kubectl -n env-authz-02 get role deployment-reader -o yaml`.

### Hint

`kubectl api-resources | grep deployments` shows that Deployments belong to the group `apps`. The rule says `apiGroups: [""]`, which is the core group. Change it with `kubectl -n env-authz-02 edit role deployment-reader`.

## Checks

- ServiceAccount release-watcher can get, list and watch Deployments in namespace env-authz-02
- Role deployment-reader has a rule for the API group apps and RoleBinding release-watcher-binding still grants it to ServiceAccount release-watcher
- ServiceAccount release-watcher can list Deployments but cannot create or delete Deployments, list Pods, get Secrets or list ConfigMaps
- ServiceAccount release-watcher can list Deployments in env-authz-02 but not in namespace default

## Solution

```bash
SA=system:serviceaccount:env-authz-02:release-watcher
k -n env-authz-02 logs deploy/release-watcher --tail=3
k auth can-i list deployments -n env-authz-02 --as=$SA               # no

k -n env-authz-02 describe rolebinding release-watcher-binding       # Role and subject are right
k -n env-authz-02 get role deployment-reader -o yaml                 # apiGroups: [""]
k api-resources | grep deployments                                   # apps/v1

k -n env-authz-02 patch role deployment-reader --type=json \
  -p '[{"op":"replace","path":"/rules/0/apiGroups","value":["apps"]}]'
# or: k -n env-authz-02 edit role deployment-reader    and change "" to "apps"

k auth can-i list deployments -n env-authz-02 --as=$SA               # yes
k -n env-authz-02 logs deploy/release-watcher --tail=3
```

Why it works: an RBAC rule matches a request only if the API group, the resource and the verb all fit. Deployments are served under `apps`, so a rule for `deployments` in the core group `""` matches nothing. The API server does not check that a rule makes sense: the Role was accepted and simply granted no access. The `Forbidden` message names the group the request was made in, which is what the rule must say. A Role can be edited in place, and RBAC changes apply at once, so the Pod does not have to be restarted. `kubectl create role` would have looked up the group by itself; the mistake comes from writing the manifest by hand. `kubectl auth can-i` with `--as` is the reliable test, whatever the application logs.
