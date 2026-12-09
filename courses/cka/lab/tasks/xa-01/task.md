---
id: xa-01
title: Give a ServiceAccount limited rights in one namespace
domain: architecture
competency: arch-rbac
host: cp1
minutes: 6
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Using RBAC authorization
    url: https://kubernetes.io/docs/reference/access-authn-authz/rbac/
  - label: kubectl auth can-i
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_auth/kubectl_auth_can-i/
---

## Task

A deployment pipeline needs an identity in namespace `xa-01`.

1. Create a ServiceAccount named `deployer` in namespace `xa-01`.
2. Create a Role named `deploy-manager` in `xa-01` that allows the verbs `get`, `list`, `watch`, `create`, `update` and `patch` on Deployments, and nothing else.
3. Bind that Role to the ServiceAccount with a RoleBinding named `deployer-binding`.
4. The pipeline must also be able to read the usual workload objects (Pods, Services and so on) in `xa-01`. Grant this by binding the existing ClusterRole `view` to the ServiceAccount with a RoleBinding named `deployer-view`.

The ServiceAccount must not get any rights outside namespace `xa-01`, and it must not be able to delete Deployments.

## Hints

### Hint

`kubectl create serviceaccount`, `kubectl create role` and `kubectl create rolebinding` do all of this without YAML. Check the flags with `kubectl create role -h`.

### Hint

A ServiceAccount is named on the command line as `--serviceaccount=<namespace>:<name>`. Deployments live in the API group `apps`, so the resource is `deployments` (kubectl works out the group for you).

### Hint

A RoleBinding may point at a ClusterRole (`--clusterrole=view`). The rights then apply only in the namespace of the RoleBinding. Test with `kubectl auth can-i <verb> <resource> -n xa-01 --as=system:serviceaccount:xa-01:deployer`.

## Checks

- ServiceAccount deployer exists in xa-01
- RoleBinding deployer-binding binds Role deploy-manager to the ServiceAccount
- deployer can get, list, watch, create, update and patch Deployments but cannot delete them
- RoleBinding deployer-view binds ClusterRole view to the ServiceAccount
- deployer can list Pods and Services in xa-01 but cannot read Secrets there or list Pods in default

## Solution

```bash
k -n xa-01 create serviceaccount deployer

k -n xa-01 create role deploy-manager \
  --verb=get,list,watch,create,update,patch --resource=deployments

k -n xa-01 create rolebinding deployer-binding \
  --role=deploy-manager --serviceaccount=xa-01:deployer

k -n xa-01 create rolebinding deployer-view \
  --clusterrole=view --serviceaccount=xa-01:deployer

# test
k -n xa-01 auth can-i create deployments --as=system:serviceaccount:xa-01:deployer   # yes
k -n xa-01 auth can-i delete deployments --as=system:serviceaccount:xa-01:deployer   # no
k -n xa-01 auth can-i get secrets --as=system:serviceaccount:xa-01:deployer          # no
k -n default auth can-i list pods --as=system:serviceaccount:xa-01:deployer          # no
```

Why it works: RBAC is purely additive. A Role lists what is allowed inside one namespace, and a RoleBinding hands those rights to a subject. A RoleBinding that refers to a ClusterRole reuses the rule list of the ClusterRole but still grants it only in the RoleBinding's own namespace, which is why `view` does not leak into `default`. A ClusterRoleBinding would have granted it everywhere. The built-in `view` role leaves out Secrets on purpose, and nothing here grants `delete`, so both stay forbidden.
