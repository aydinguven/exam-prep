---
id: env-authz-01
title: Let a ServiceAccount read Pods and their logs
domain: environment
competency: env-authz
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Using RBAC authorization
    url: https://kubernetes.io/docs/reference/access-authn-authz/rbac/
  - label: kubectl create role
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/kubectl_create_role/
  - label: kubectl auth can-i
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_auth/kubectl_auth_can-i/
---

## Task

A log shipper will run in namespace `env-authz-01` as the ServiceAccount `log-collector`, which already exists. It has to find the Pods of the namespace and read their logs.

1. Create a Role named `pod-log-reader` in namespace `env-authz-01` that allows the verbs `get`, `list` and `watch` on Pods, and the verb `get` on the logs of Pods (the subresource `pods/log`).
2. Create a RoleBinding named `log-collector-binding` in the same namespace that grants this Role to the ServiceAccount `log-collector`.

The ServiceAccount must get nothing else: it must not be able to create or delete anything, read other kinds of objects, or read Pods in other namespaces.

## Hints

### Hint

Both objects can be made without YAML: `kubectl create role -h` and `kubectl create rolebinding -h` show examples. Do not forget `-n env-authz-01` on both.

### Hint

A subresource is written `<resource>/<subresource>`, so the logs of Pods are `pods/log`. `--resource` takes a comma-separated list.

### Hint

On the command line a ServiceAccount is `<namespace>:<name>`: `--serviceaccount=env-authz-01:log-collector`. Test as the ServiceAccount, not as yourself: `kubectl auth can-i list pods -n env-authz-01 --as=system:serviceaccount:env-authz-01:log-collector`. For the logs add `--subresource=log` to `get pods`.

## Checks

- Role pod-log-reader exists and RoleBinding log-collector-binding refers to it
- ServiceAccount log-collector can get, list and watch Pods in namespace env-authz-01
- ServiceAccount log-collector can get the logs of Pods (pods/log)
- ServiceAccount log-collector can list Pods but cannot create or delete Pods, get Secrets, list ConfigMaps or list Deployments
- ServiceAccount log-collector can list Pods in env-authz-01 but not in namespace default

## Solution

```bash
k -n env-authz-01 create role pod-log-reader --verb=get,list,watch --resource=pods,pods/log
k -n env-authz-01 create rolebinding log-collector-binding \
  --role=pod-log-reader --serviceaccount=env-authz-01:log-collector

SA=system:serviceaccount:env-authz-01:log-collector
k auth can-i list pods -n env-authz-01 --as=$SA                      # yes
k auth can-i get pods --subresource=log -n env-authz-01 --as=$SA     # yes
k auth can-i delete pods -n env-authz-01 --as=$SA                    # no
k auth can-i --list -n env-authz-01 --as=$SA
```

`kubectl create role` writes one rule, so the three verbs apply to both resources. That is accepted here, because `list` and `watch` mean nothing on `pods/log`. The exact form has two rules and needs a manifest:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: pod-log-reader
  namespace: env-authz-01
rules:
- apiGroups: [""]
  resources: ["pods"]
  verbs: ["get", "list", "watch"]
- apiGroups: [""]
  resources: ["pods/log"]
  verbs: ["get"]
```

Why it works: a ServiceAccount starts with no rights. A Role is a list of allowed verbs on resources in one namespace, and a RoleBinding hands that list to a subject, so `log-collector` can now do exactly what the Role lists and only in `env-authz-01`. Reading a log is a request to the subresource `pods/log`, which `get` on `pods` does not cover. Binding a built-in role such as `view` or `edit` instead would also let the ServiceAccount read ConfigMaps and Deployments, which the task forbids. `--as` makes kubectl act as another identity, and the user name of a ServiceAccount is always `system:serviceaccount:<namespace>:<name>`.
