---
id: arch-rbac
title: Manage role based access control (RBAC)
domain: architecture
competency: arch-rbac
order: 3
minutes: 25
---

## The idea

Every request to the API server goes through two questions. **Authentication**: who are you? **Authorization**: are you allowed to do this? RBAC answers the second one.

RBAC has only four kinds of object, in two pairs:

- A **Role** or **ClusterRole** is a list of permissions: which verbs (`get`, `list`, `create`, `delete` and so on) on which resources (`pods`, `deployments`, `nodes`).
- A **RoleBinding** or **ClusterRoleBinding** gives such a list to someone: a user, a group, or a ServiceAccount.

There are no "deny" rules. Everything is forbidden until some binding allows it, and permissions from several bindings add up.

| Object | Lives in | Can grant |
|---|---|---|
| Role | one namespace | namespaced resources in that namespace |
| ClusterRole | the cluster | anything, including cluster-scoped resources such as nodes and PersistentVolumes |
| RoleBinding | one namespace | a Role, or a ClusterRole, **inside that namespace only** |
| ClusterRoleBinding | the cluster | a ClusterRole, in every namespace and for cluster-scoped resources |

Who can be a subject:

- A **ServiceAccount**: an identity for Pods, a real object in a namespace. Its user name is `system:serviceaccount:<namespace>:<name>`.
- A **User** or **Group**: just names. Kubernetes has no user objects. With certificate login, the user name is the certificate's CN and the groups are its O fields.

## The fast way: four commands

```bash
# Role: verbs on resources in a namespace
kubectl -n shop create role pod-reader --verb=get,list,watch --resource=pods

# RoleBinding: give it to a ServiceAccount (format namespace:name) or a user
kubectl -n shop create rolebinding read-pods --role=pod-reader --serviceaccount=shop:reporter
kubectl -n shop create rolebinding jane-read --role=pod-reader --user=jane

# ClusterRole and ClusterRoleBinding: the same, without a namespace
kubectl create clusterrole node-viewer --verb=get,list,watch --resource=nodes
kubectl create clusterrolebinding view-nodes --clusterrole=node-viewer --serviceaccount=shop:reporter

# A RoleBinding to a ClusterRole: reuse built-in roles in one namespace
kubectl -n shop create rolebinding shop-view --clusterrole=view --user=jane
```

Add `--dry-run=client -o yaml` to any of them to get the manifest. This is what the first two look like:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: pod-reader
  namespace: shop
rules:
- apiGroups: [""]              # "" is the core group: pods, services, configmaps, secrets
  resources: ["pods"]
  verbs: ["get", "list", "watch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: read-pods
  namespace: shop
roleRef:                       # which Role; cannot be changed later
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: pod-reader
subjects:                      # who gets it; can be edited
- kind: ServiceAccount
  name: reporter
  namespace: shop
```

Details that matter in rules:

- `apiGroups` must fit the resource: `""` for core resources, `apps` for Deployments, `batch` for Jobs. `kubectl api-resources` shows the group of everything. `kubectl create role` fills it in for you.
- Subresources are named with a slash: `pods/log`, `pods/exec`, `deployments/scale`.
- `--resource-name=web` limits a rule to one named object.

Built-in ClusterRoles worth knowing: `cluster-admin` (everything), `admin`, `edit`, `view` (read-only, without Secrets).

## Testing: kubectl auth can-i

Never guess. Ask the API server, pretending to be the subject:

```bash
kubectl auth can-i list pods -n shop --as=system:serviceaccount:shop:reporter   # yes / no
kubectl auth can-i delete pods -n shop --as=jane
kubectl auth can-i list nodes --as=jane --as-group=developers
kubectl auth can-i --list -n shop --as=jane          # everything jane may do in shop
kubectl auth whoami                                   # who the API server thinks you are
```

`--as` works with any kubectl command, for example `kubectl get pods -n shop --as=jane`.

## Finding out why access is denied

| Symptom | Cause | Fix |
|---|---|---|
| `Forbidden`, binding exists | `roleRef` names a Role that does not exist (typo) | Delete and recreate the binding; `roleRef` is immutable |
| `Forbidden`, Role exists | Subject wrong: wrong name, or the ServiceAccount's `namespace` is wrong or missing | `kubectl edit rolebinding`, fix `subjects` |
| Works in one namespace only | A RoleBinding was used where a ClusterRoleBinding was meant | Create the ClusterRoleBinding |
| Cannot read nodes or PVs | They are cluster-scoped; a Role cannot grant them | ClusterRole plus ClusterRoleBinding |
| `get` works, `list` does not | The verb is missing from the Role | `kubectl edit role` |
| Deployments forbidden, Pods fine | Wrong `apiGroups` (`""` instead of `apps`) | Fix the group |

Useful views: `kubectl -n shop describe rolebinding read-pods`, `kubectl -n shop get rolebindings -o wide`, `kubectl get clusterrolebindings -o wide | grep reporter`.

## Certificates for users

A person gets access with a client certificate signed by the cluster CA. The flow uses the CertificateSigningRequest API:

```bash
openssl genrsa -out jane.key 2048
openssl req -new -key jane.key -out jane.csr -subj "/CN=jane"
# put `base64 -w0 < jane.csr` into spec.request of a CertificateSigningRequest
# with signerName kubernetes.io/kube-apiserver-client and usages ["client auth"]
kubectl certificate approve jane
kubectl get csr jane -o jsonpath='{.status.certificate}' | base64 -d > jane.crt
```

The manifest is in the docs page linked below. The certificate only proves who jane is. She still needs a binding before she can do anything.

## Exam traps

- `--serviceaccount=reporter` without the namespace. The format is always `namespace:name`.
- Forgetting `-n` on a Role or RoleBinding, so it lands in `default`.
- Trying to `kubectl edit` the `roleRef` of a binding. Delete and create it again.
- Using a ClusterRoleBinding when the task says "only in namespace X". That grants the rights everywhere.
- Testing with your own admin identity. Always add `--as`.

## Find it in the docs

- [Using RBAC authorization](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)
- [Issue a certificate for a Kubernetes API client using a CertificateSigningRequest](https://kubernetes.io/docs/tasks/tls/certificate-issue-client-csr/)
- [Service accounts](https://kubernetes.io/docs/concepts/security/service-accounts/)

## Try it

```bash
kubectl get clusterroles | head -20
kubectl describe clusterrole view | head -30
kubectl auth whoami
kubectl auth can-i --list --as=system:serviceaccount:default:default
kubectl create role demo --verb=get,list --resource=pods,deployments --dry-run=client -o yaml
kubectl create rolebinding demo --role=demo --serviceaccount=default:default --dry-run=client -o yaml
```

Then do the tasks for this topic.
