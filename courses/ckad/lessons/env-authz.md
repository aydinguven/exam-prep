---
id: env-authz
title: Authentication, authorization and admission control
domain: environment
competency: env-authz
order: 2
minutes: 27
---

## The idea

Every request to the API server, from `kubectl` or from a Pod, passes three gates in this order:

1. **Authentication**: who are you? The server derives a user name and groups from a certificate or a token. Failure is `401 Unauthorized`.
2. **Authorization**: may this identity use this verb on this resource? Failure is `403 Forbidden`.
3. **Admission control**: is the object itself acceptable here? It runs only for requests that create, change or delete something, and it can also fill in missing fields.

You do not configure the gates in the CKAD. You must recognise which one stopped you, because each has its fix in a different place.

## Authentication: who you are

- **People** are in the kubeconfig: `kubectl config view` shows a client certificate or a token per user. There are no User objects; the name is whatever the certificate says.
- **Pods** use a **ServiceAccount**, a real object in a namespace. Its short-lived token is mounted into the Pod, and its user name is `system:serviceaccount:<namespace>:<name>`. The ServiceAccounts lesson has the details.

`kubectl auth whoami` prints the identity the API server sees for you.

## Authorization with RBAC

RBAC only adds permissions. Nothing is allowed until a binding grants it, and there are no deny rules.

| Object | Scope | What it is |
|---|---|---|
| Role | one namespace | a list of verbs on resources |
| ClusterRole | cluster | the same, reusable, also for cluster-scoped resources such as nodes |
| RoleBinding | one namespace | grants a Role or a ClusterRole to subjects, in that namespace only |
| ClusterRoleBinding | cluster | grants a ClusterRole in every namespace |

The fast way is two commands:

```bash
kubectl -n shop create role pod-reader --verb=get,list,watch --resource=pods,pods/log
kubectl -n shop create rolebinding read-pods --role=pod-reader --serviceaccount=shop:reporter

kubectl -n shop create rolebinding jane-view --clusterrole=view --user=jane   # built-in read-only role
kubectl -n shop create role one-config --verb=get,update --resource=configmaps --resource-name=app-settings
```

`--resource-name` limits a rule to objects with that name (`resourceNames` in the YAML). Besides `--user` and `--serviceaccount` a binding takes `--group`, for example `--group=system:serviceaccounts:shop` for every ServiceAccount of the namespace `shop`.

The built-in ClusterRoles to know are `view` (read, but not Secrets), `edit` (read and write, but not Roles and RoleBindings), `admin` (everything inside a namespace) and `cluster-admin` (everything).

A Role cannot grant access to cluster-scoped resources such as nodes, PersistentVolumes and namespaces, or to all namespaces at once. That takes the cluster-wide pair, which has no `-n`:

```bash
kubectl create clusterrole node-reader --verb=get,list,watch --resource=nodes
kubectl create clusterrolebinding read-nodes --clusterrole=node-reader --serviceaccount=shop:reporter
```

Add `--dry-run=client -o yaml` to get the manifests:

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: pod-reader
  namespace: shop
rules:
- apiGroups: [""]                  # "" is the core group: pods, services, configmaps, secrets
  resources: ["pods", "pods/log"]  # a subresource is written with a slash
  verbs: ["get", "list", "watch"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: read-pods
  namespace: shop
roleRef:                           # which Role; cannot be changed later
  apiGroup: rbac.authorization.k8s.io
  kind: Role
  name: pod-reader
subjects:                          # who gets it; can be edited
- kind: ServiceAccount
  name: reporter
  namespace: shop
```

`apiGroups` must fit the resource: `""` for core resources, `apps` for Deployments, `batch` for Jobs and CronJobs, `networking.k8s.io` for Ingresses. `kubectl api-resources` shows the group of every resource, and `kubectl create role` fills it in for you. A rule with the wrong group is accepted and grants nothing.

## Test it: kubectl auth can-i

Ask the API server while impersonating the subject with `--as`:

```bash
SA=system:serviceaccount:shop:reporter
kubectl auth can-i list pods -n shop --as=$SA                    # yes or no
kubectl auth can-i get pods --subresource=log -n shop --as=$SA   # a subresource
kubectl auth can-i list deployments.apps -n shop --as=$SA
kubectl auth can-i --list -n shop --as=$SA                       # everything it may do
```

A denied request looks like this, in `kubectl` output or in an application's log:

```
Error from server (Forbidden): pods is forbidden: User "system:serviceaccount:shop:reporter" cannot list resource "pods" in API group "" in the namespace "shop"
```

It names the user, the verb, the resource and the API group: exactly what the Role must contain.

## Admission control

Admission controllers are plug-ins inside the API server. Mutating ones run first and may change the object, validating ones then accept or reject it. Reads never pass through them.

| Controller | What it does | Rejection contains |
|---|---|---|
| LimitRanger | applies the defaults of a LimitRange, enforces its min and max | `maximum cpu usage per Container is ...` |
| ResourceQuota | refuses objects that exceed the namespace quota | `exceeded quota: ...` |
| PodSecurity | checks Pods against the namespace's Pod Security Standard | `violates PodSecurity "restricted:latest": ...` |

These rejections also say `Forbidden`, but they name a policy instead of a user and a verb.

**Pod Security Admission** is switched on per namespace with labels:

```bash
kubectl label namespace shop pod-security.kubernetes.io/enforce=baseline pod-security.kubernetes.io/warn=restricted
```

The mode is `enforce` (reject the Pod), `warn` (accept it, print a warning) or `audit` (accept it, note it in the audit log). The level is `privileged` (no restrictions), `baseline` (no privileged containers, host namespaces, hostPath volumes or host ports) or `restricted` (baseline plus the settings below).

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: safe
spec:
  securityContext:
    runAsNonRoot: true             # required by restricted
    runAsUser: 1000                # needed when the image would start as root
    seccompProfile:
      type: RuntimeDefault         # or Localhost
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "3600"]
    securityContext:
      allowPrivilegeEscalation: false
      capabilities:
        drop: ["ALL"]
```

`enforce` looks at Pods only. A Deployment whose Pod template violates the level is accepted, and its ReplicaSet then fails to create Pods: `kubectl get deploy` shows `0/3` and there are no Pods to describe. The message is in the ReplicaSet's events (`kubectl describe rs`, reason `FailedCreate`). Quota and LimitRange rejections show up the same way.

A **ValidatingAdmissionPolicy** is a rule an administrator writes as a CEL expression, for example `object.spec.replicas <= 5`, and binds to namespaces. You only meet its rejection, which names the policy and the failed expression, and you adapt your manifest.

## Exam traps

- `--serviceaccount` needs `<namespace>:<name>`. Forgetting `-n` puts the Role in `default`.
- `kubectl auth can-i get pods/log` asks about a Pod named `log`. Use `--subresource=log`.
- Testing without `--as` tests your own admin identity and always says yes.
- `roleRef` is immutable: delete the binding and create it again.
- `runAsNonRoot: true` with an image that starts as root is admitted, but the container stays in `CreateContainerConfigError`. Add a non-zero `runAsUser`.
- Pod Security labels act on new Pods. Running Pods are not removed.

## Find it in the docs

- [Using RBAC authorization](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)
- [Controlling access to the Kubernetes API](https://kubernetes.io/docs/concepts/security/controlling-access/)
- [Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/)
- [Enforce Pod Security Standards with namespace labels](https://kubernetes.io/docs/tasks/configure-pod-container/enforce-standards-namespace-labels/)
- [Admission control in Kubernetes](https://kubernetes.io/docs/reference/access-authn-authz/admission-controllers/)

## Try it

```bash
kubectl create namespace try-authz
kubectl -n try-authz create serviceaccount reporter
kubectl -n try-authz create role pod-reader --verb=get,list,watch --resource=pods,pods/log
kubectl -n try-authz create rolebinding read-pods --role=pod-reader --serviceaccount=try-authz:reporter
kubectl auth can-i list pods -n try-authz --as=system:serviceaccount:try-authz:reporter     # yes
kubectl auth can-i delete pods -n try-authz --as=system:serviceaccount:try-authz:reporter   # no
kubectl -n try-authz get pods --as=system:serviceaccount:try-authz:reporter
kubectl -n try-authz get secrets --as=system:serviceaccount:try-authz:reporter              # Forbidden

kubectl label namespace try-authz pod-security.kubernetes.io/enforce=restricted pod-security.kubernetes.io/warn=restricted
kubectl -n try-authz run web --image=nginx:1.27                   # Forbidden, with the reasons
kubectl -n try-authz create deployment web --image=nginx:1.27     # a warning, but created
kubectl -n try-authz get deploy,pods                              # 0/1 and no Pods
kubectl -n try-authz describe rs | tail -n 5                      # FailedCreate
kubectl delete namespace try-authz
```

Then do the tasks for this topic.
