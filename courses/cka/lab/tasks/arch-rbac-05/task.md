---
id: arch-rbac-05
title: Run a Deployment under its own ServiceAccount
domain: architecture
competency: arch-rbac
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Using RBAC authorization
    url: https://kubernetes.io/docs/reference/access-authn-authz/rbac/
  - label: Configure service accounts for Pods
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-service-account/
---

## Task

In namespace `arch-rbac-05` the Deployment `reporter` runs under the namespace's `default` ServiceAccount. Its application needs to read the Pods of its own namespace and nothing else.

1. Create a ServiceAccount named `pod-lister` in the namespace.
2. Create a Role named `pod-list` that allows the verbs `get` and `list` on Pods, and a RoleBinding named `pod-lister-binding` that grants it to the ServiceAccount.
3. Make the Deployment `reporter` run its Pods as `pod-lister`.

Do not change the `default` ServiceAccount.

## Hints

### Hint

The first two steps are three `kubectl create` commands: `serviceaccount`, `role` and `rolebinding`. In `--serviceaccount` the format is `namespace:name`.

### Hint

The identity of a Pod is the field `serviceAccountName` in its `spec`. In a Deployment it sits in the Pod template. It cannot be changed on a running Pod, so the Deployment has to roll out new ones.

### Hint

`kubectl -n arch-rbac-05 set serviceaccount deployment reporter pod-lister` writes the field and starts the rollout. Test the permissions with `kubectl auth can-i list pods -n arch-rbac-05 --as=system:serviceaccount:arch-rbac-05:pod-lister`.

## Checks

- ServiceAccount pod-lister exists in namespace arch-rbac-05
- Role pod-list and RoleBinding pod-lister-binding exist
- pod-lister can get and list Pods in the namespace
- pod-lister cannot delete Pods and cannot read Secrets
- The default ServiceAccount cannot list Pods
- The Pod template of Deployment reporter names the ServiceAccount pod-lister
- Every running Pod of Deployment reporter runs as pod-lister

## Solution

```bash
k -n arch-rbac-05 create serviceaccount pod-lister
k -n arch-rbac-05 create role pod-list --verb=get,list --resource=pods
k -n arch-rbac-05 create rolebinding pod-lister-binding --role=pod-list --serviceaccount=arch-rbac-05:pod-lister
k -n arch-rbac-05 set serviceaccount deployment reporter pod-lister
k -n arch-rbac-05 rollout status deployment/reporter

k auth can-i list pods -n arch-rbac-05 --as=system:serviceaccount:arch-rbac-05:pod-lister
k -n arch-rbac-05 get pods -o custom-columns=NAME:.metadata.name,SA:.spec.serviceAccountName
```

Why it works: a Role and a RoleBinding give rights to an identity, here the ServiceAccount `pod-lister`. A Pod only has those rights when it runs as that identity, which is what `spec.serviceAccountName` in the Pod template decides. `kubectl set serviceaccount` changes the template, and because the field cannot change on an existing Pod, the Deployment replaces its Pods. The new Pods get a token for `pod-lister` mounted at `/var/run/secrets/kubernetes.io/serviceaccount/token`. The `default` ServiceAccount was left alone, so other Pods in the namespace gained nothing.
