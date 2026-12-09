---
id: arch-rbac-01
title: Give a ServiceAccount rights on Deployments
domain: architecture
competency: arch-rbac
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Using RBAC authorization
    url: https://kubernetes.io/docs/reference/access-authn-authz/rbac/
  - label: kubectl auth can-i
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_auth/kubectl_auth_can-i/
---

## Task

A CI pipeline will manage Deployments in namespace `arch-rbac-01`.

1. Create a ServiceAccount named `deployer` in namespace `arch-rbac-01`.
2. Create a Role named `deploy-manager` in that namespace that allows the verbs `get`, `list`, `watch`, `create`, `update` and `patch` on `deployments`. Nothing else.
3. Create a RoleBinding named `deployer-binding` that grants the Role to the ServiceAccount.

The ServiceAccount must not be able to delete Deployments, and must have no rights outside the namespace.

## Hints

### Hint

All three objects can be made with `kubectl create`, no YAML needed: `kubectl create serviceaccount`, `kubectl create role`, `kubectl create rolebinding`. Each has `-h` with examples.

### Hint

Deployments live in the API group `apps`. With `kubectl create role` you write the resource as `deployments` (kubectl looks up the group) or `deployments.apps`.

### Hint

A ServiceAccount is named `<namespace>:<name>` on the command line: `--serviceaccount=arch-rbac-01:deployer`. Test with `kubectl auth can-i create deployments -n arch-rbac-01 --as=system:serviceaccount:arch-rbac-01:deployer`.

## Checks

- ServiceAccount deployer exists in namespace arch-rbac-01
- Role deploy-manager and RoleBinding deployer-binding exist
- deployer can get, list, watch, create, update and patch Deployments in the namespace
- deployer cannot delete Deployments
- deployer cannot read Pods or Secrets in the namespace
- deployer has no rights on Deployments in namespace default

## Solution

```bash
k -n arch-rbac-01 create serviceaccount deployer

k -n arch-rbac-01 create role deploy-manager \
  --verb=get,list,watch,create,update,patch --resource=deployments

k -n arch-rbac-01 create rolebinding deployer-binding \
  --role=deploy-manager --serviceaccount=arch-rbac-01:deployer

# test as the ServiceAccount
k auth can-i create deployments -n arch-rbac-01 --as=system:serviceaccount:arch-rbac-01:deployer   # yes
k auth can-i delete deployments -n arch-rbac-01 --as=system:serviceaccount:arch-rbac-01:deployer   # no
k auth can-i --list -n arch-rbac-01 --as=system:serviceaccount:arch-rbac-01:deployer
```

Why it works: RBAC only ever adds permissions. A Role is a list of allowed verbs on resources inside one namespace, and a RoleBinding hands that list to a subject. The ServiceAccount starts with nothing, so after the binding it can do exactly what the Role lists, and only in `arch-rbac-01`. `--as` makes kubectl impersonate another identity, and a ServiceAccount's user name is always `system:serviceaccount:<namespace>:<name>`.
