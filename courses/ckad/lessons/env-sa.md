---
id: env-sa
title: ServiceAccounts and the identity of a Pod
domain: environment
competency: env-sa
order: 7
minutes: 20
---

## The idea

Every request to the API server comes from someone. People are users. Programs that run in Pods use a **ServiceAccount**: a small namespaced object that is nothing more than a name the API server recognises.

Every namespace has a ServiceAccount called `default`. A Pod that does not name one runs under `default`. The kubelet gives each Pod a **token** for its ServiceAccount, mounted as a file, and a client library that talks to the API from inside the Pod sends that token.

A ServiceAccount is only an identity. What it may do is decided by RBAC: a Role lists permissions and a RoleBinding gives them to the account (see the lesson on authorization). The `default` account has no permissions worth mentioning, so an application that needs the API gets its own ServiceAccount with exactly the rights it needs.

## Create one and use it

```bash
kubectl create serviceaccount reporter
kubectl get serviceaccounts                    # short: sa
kubectl set serviceaccount deployment/web reporter
kubectl get pods -o custom-columns=NAME:.metadata.name,SA:.spec.serviceAccountName
```

In a manifest the field is `spec.serviceAccountName`:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: report
spec:
  serviceAccountName: reporter        # must exist in the Pod's namespace
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "3600"]
```

`serviceAccountName` cannot be changed on an existing Pod: delete the Pod and create it again. In a Deployment the field is in the Pod template (`spec.template.spec.serviceAccountName`), so changing it there, by hand or with `kubectl set serviceaccount`, starts a rollout and the new Pods use the new account. `kubectl run` has no flag for it: generate the Pod with `--dry-run=client -o yaml` and add the line.

## The token inside the Pod

```bash
kubectl exec report -- ls /var/run/secrets/kubernetes.io/serviceaccount
# ca.crt  namespace  token
```

| File | Content |
|---|---|
| `token` | A signed token (a JWT) that says "I am ServiceAccount reporter in namespace X" |
| `ca.crt` | The certificate to verify the API server with |
| `namespace` | The Pod's namespace |

The token is time-limited (about an hour), the kubelet replaces it before it expires, and it stops being valid when the Pod is deleted. It comes from a projected volume named `kube-api-access-<random>` that is added to every Pod automatically. A ServiceAccount no longer gets a Secret with a permanent token: `kubectl get secrets` shows none for it.

A Pod can also ask for a second token of its own, for another system that checks ServiceAccount tokens. You choose who it is for (`audience`), how long it lives and where the file goes:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: report
spec:
  serviceAccountName: reporter
  containers:
  - name: app
    image: busybox:1.36
    command: ["sleep", "3600"]
    volumeMounts:
    - name: vault-token
      mountPath: /var/run/secrets/tokens
  volumes:
  - name: vault-token
    projected:
      sources:
      - serviceAccountToken:
          path: vault-token            # file name below the mount path
          expirationSeconds: 7200
          audience: vault
```

## Turn the token off

A Pod that never calls the API does not need a credential for it. `automountServiceAccountToken: false` removes the mount. Set it on the Pod:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: cache
spec:
  automountServiceAccountToken: false
  containers:
  - name: cache
    image: redis:7
```

or on the ServiceAccount, where it applies to every Pod that uses the account:

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: no-api
automountServiceAccountToken: false     # top level, not under spec
```

If both are set, the Pod's value wins. Either way only new Pods are affected.

## Issue a token by hand

```bash
kubectl create token reporter                    # prints a token, valid for about an hour
kubectl create token reporter --duration=2h      # ask for a lifetime
kubectl create token reporter --duration=30m > token.txt
```

If something really needs a token that does not expire, create a Secret of the type `kubernetes.io/service-account-token` with the annotation `kubernetes.io/service-account.name: reporter`. The control plane fills in its `token` key. Avoid it unless a task asks for it.

The token from `kubectl create token` is created on request and stored nowhere. It cannot be listed or extended; when it expires you issue a new one. It has three parts separated by dots, and the middle part is base64-encoded JSON with the subject (`sub`), the issue time (`iat`) and the expiry (`exp`).

## ServiceAccounts in RBAC

To the API server a ServiceAccount is the user `system:serviceaccount:<namespace>:<name>`. You need that form in two places:

```bash
# grant: a RoleBinding names the account as namespace:name
kubectl create role pod-reader --verb=get,list,watch --resource=pods
kubectl create rolebinding reporter-reads --role=pod-reader --serviceaccount=shop:reporter

# test: ask the API server as that account
kubectl auth can-i list pods -n shop --as=system:serviceaccount:shop:reporter      # yes
kubectl auth can-i delete pods -n shop --as=system:serviceaccount:shop:reporter    # no

# find out who may do what
kubectl get rolebindings -o wide       # ROLE and the SERVICEACCOUNTS it is bound to
```

## Pull secrets on a ServiceAccount

A ServiceAccount can carry the names of registry credentials. Every new Pod that uses the account gets them added as `imagePullSecrets`, so you do not repeat them in each Pod:

```bash
kubectl patch serviceaccount reporter -p '{"imagePullSecrets":[{"name":"regcred"}]}'
```

## Exam traps

| Symptom | Cause | Fix |
|---|---|---|
| Deployment shows `0/2`, no Pods exist | The ServiceAccount named in the template does not exist; the ReplicaSet's events say `serviceaccount "x" not found` | Create the ServiceAccount, or correct the name |
| `Forbidden: User "system:serviceaccount:ns:default" cannot list ...` in the logs | The Pod runs under `default` | Set `serviceAccountName` to the account that has the RoleBinding |
| `kubectl edit pod` refuses the change | `serviceAccountName` is immutable on a Pod | Recreate the Pod, or change the Deployment |
| Token directory still there after changing the ServiceAccount | Existing Pods keep their mounts | `kubectl rollout restart deployment/<name>` |

- `--serviceaccount=` in `kubectl create rolebinding` needs `<namespace>:<name>`. With the name alone the command fails.
- `automountServiceAccountToken` sits at the top level of a ServiceAccount, and under `spec` in a Pod.
- A ServiceAccount exists in one namespace. A Pod cannot use one from another namespace.

## Find it in the docs

- [Service Accounts](https://kubernetes.io/docs/concepts/security/service-accounts/)
- [Configure Service Accounts for Pods](https://kubernetes.io/docs/tasks/configure-pod-container/configure-service-account/) (automount, tokens, imagePullSecrets)
- [kubectl create token](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/kubectl_create_token/)
- [Using RBAC Authorization](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)

## Try it

```bash
kubectl create namespace try-sa
kubectl -n try-sa create serviceaccount reporter
kubectl -n try-sa create deployment web --image=nginx:1.27
kubectl -n try-sa get pods -o custom-columns=NAME:.metadata.name,SA:.spec.serviceAccountName

kubectl -n try-sa set serviceaccount deployment/web reporter
kubectl -n try-sa rollout status deployment/web
kubectl -n try-sa exec deploy/web -- ls /var/run/secrets/kubernetes.io/serviceaccount

kubectl -n try-sa auth can-i list pods --as=system:serviceaccount:try-sa:reporter     # no
kubectl -n try-sa create role pod-reader --verb=get,list --resource=pods
kubectl -n try-sa create rolebinding reporter-reads --role=pod-reader --serviceaccount=try-sa:reporter
kubectl -n try-sa auth can-i list pods --as=system:serviceaccount:try-sa:reporter     # yes

kubectl -n try-sa create token reporter --duration=10m | cut -d. -f2 | base64 -d 2>/dev/null; echo    # the JSON payload: sub, iat, exp
kubectl delete namespace try-sa
```

Then do the tasks for this topic.
