---
id: arch-rbac-03
title: A ServiceAccount is forbidden to list Pods
domain: architecture
competency: arch-rbac
host: cp1
minutes: 7
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Using RBAC authorization
    url: https://kubernetes.io/docs/reference/access-authn-authz/rbac/
---

## Task

In namespace `arch-rbac-03` a reporting tool runs as ServiceAccount `reporter`. It should be able to `get`, `list` and `watch` Pods in that namespace. A colleague created the Role `pod-reader` and the RoleBinding `reporter-binding` for this, but the tool still gets `Forbidden`.

Find the mistake and fix it.

When you finish, the RoleBinding `reporter-binding` must grant the Role `pod-reader` to the ServiceAccount `reporter`. Do not change the Role, and do not give the ServiceAccount any other rights.

## Hints

### Hint

Reproduce it first: `kubectl auth can-i list pods -n arch-rbac-03 --as=system:serviceaccount:arch-rbac-03:reporter`. Then read all three pieces: the ServiceAccount, the Role, and the RoleBinding (`kubectl -n arch-rbac-03 describe rolebinding reporter-binding`).

### Hint

A RoleBinding has two halves: `roleRef` (which Role) and `subjects` (who). Compare every name in the binding with the names of the objects that really exist. The API server accepts a binding to a Role that does not exist.

### Hint

`roleRef` cannot be edited after creation. Delete the RoleBinding and create it again with the right `--role`.

## Checks

- reporter can get, list and watch Pods in namespace arch-rbac-03
- RoleBinding reporter-binding refers to Role pod-reader
- RoleBinding reporter-binding has the ServiceAccount reporter of namespace arch-rbac-03 as subject
- Role pod-reader still allows only get, list and watch on pods
- reporter cannot delete Pods or read Secrets

## Solution

```bash
k auth can-i list pods -n arch-rbac-03 --as=system:serviceaccount:arch-rbac-03:reporter   # no

k -n arch-rbac-03 get role
k -n arch-rbac-03 describe rolebinding reporter-binding
# Role:  Kind: Role  Name: pod-viewer     <- no such Role, the real one is pod-reader

k -n arch-rbac-03 delete rolebinding reporter-binding
k -n arch-rbac-03 create rolebinding reporter-binding \
  --role=pod-reader --serviceaccount=arch-rbac-03:reporter

k auth can-i list pods -n arch-rbac-03 --as=system:serviceaccount:arch-rbac-03:reporter   # yes
```

Why it works: a RoleBinding stores the name of a Role, and nothing checks that the Role exists. A binding to a missing Role grants nothing and produces no error or event, so the only way to find it is to compare names. `roleRef` is immutable (`kubectl edit` is refused), which is why the binding has to be deleted and created again. Subjects, in contrast, can be edited in place.
