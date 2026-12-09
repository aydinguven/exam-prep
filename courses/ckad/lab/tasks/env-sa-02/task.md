---
id: env-sa-02
title: Find the ServiceAccount with the right permissions and issue a token for it
domain: environment
competency: env-sa
host: cp1
minutes: 9
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Service Accounts
    url: https://kubernetes.io/docs/concepts/security/service-accounts/
  - label: Configure Service Accounts for Pods
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-service-account/
  - label: kubectl create token
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/kubectl_create_token/
  - label: Using RBAC Authorization
    url: https://kubernetes.io/docs/reference/access-authn-authz/rbac/
---

## Task

Deployment `watcher` in namespace `env-sa-02` has to list the Pods of its own namespace through the Kubernetes API. It runs under the `default` ServiceAccount, which is not allowed to do that.

The namespace has three more ServiceAccounts. The permissions are already in place: exactly one of the three may `list` Pods in `env-sa-02`.

1. Find that ServiceAccount and make the Pods of `watcher` run under it. Do not create or change any Role or RoleBinding.
2. A colleague wants to test the same identity from a laptop. Issue a new token for that ServiceAccount that is valid for `2` hours and write it to `/opt/ckad/env-sa-02/token.txt`: only the token, on one line.

## Hints

### Hint

A ServiceAccount gets permissions through a RoleBinding that names it as a subject. `kubectl -n env-sa-02 get rolebindings -o wide` shows, per binding, the Role and the ServiceAccounts. `kubectl -n env-sa-02 describe role <name>` shows the verbs. Read them carefully: `get` is not `list`.

### Hint

You can also ask the API server directly, as the ServiceAccount: `kubectl -n env-sa-02 auth can-i list pods --as=system:serviceaccount:env-sa-02:<name>`.

### Hint

`kubectl set serviceaccount deployment/watcher <name>` switches the Deployment. `kubectl create token <name>` prints a token; `kubectl create token --help` shows the flag for the lifetime. Redirect the output into the file.

## Checks

- Deployment watcher has 2 ready replicas and all its Pods run under the ServiceAccount that may list Pods
- /opt/ckad/env-sa-02/token.txt holds a token whose subject is that ServiceAccount
- The token was issued for 2 hours (exp minus iat is 7200 seconds)
- The API server accepts the token as that ServiceAccount

## Solution

```bash
k -n env-sa-02 get sa
k -n env-sa-02 get rolebindings -o wide       # bind-1: role-a/svc-amber, bind-2: role-c/svc-green, bind-3: role-b/svc-blue
k -n env-sa-02 describe role role-a role-b    # role-a: get pods; role-b: get, list, watch pods

for sa in svc-amber svc-blue svc-green; do
  echo -n "$sa: "; k -n env-sa-02 auth can-i list pods --as=system:serviceaccount:env-sa-02:$sa
done                                           # only svc-blue answers yes

k -n env-sa-02 set serviceaccount deployment/watcher svc-blue
k -n env-sa-02 rollout status deployment/watcher

k -n env-sa-02 create token svc-blue --duration=2h > /opt/ckad/env-sa-02/token.txt
```

Why it works: RBAC grants permissions to subjects, and a ServiceAccount is the subject `system:serviceaccount:<namespace>:<name>`. Only `bind-3` connects a Role with the verb `list` on Pods to a ServiceAccount, and that is `svc-blue`; `svc-amber` may only `get` a Pod whose name it already knows. Setting `serviceAccountName` in the Pod template makes the new Pods mount a token for `svc-blue`, so their API requests are made under that name. `kubectl create token` asks the API server for a fresh, signed, time-limited token for the account: nothing is stored in a Secret, and the token cannot be extended, only replaced by a new one. The token is a JWT; its middle part, base64-decoded, shows the subject in `sub` and the lifetime in `iat` and `exp`.
