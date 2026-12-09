---
id: env-sa-01
title: Give one workload its own identity and take the token away from another
domain: environment
competency: env-sa
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Configure Service Accounts for Pods
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-service-account/
  - label: Service Accounts
    url: https://kubernetes.io/docs/concepts/security/service-accounts/
---

## Task

In namespace `env-sa-01` two Deployments are running, `ledger` and `cache`, each with 2 replicas. Both use the namespace's `default` ServiceAccount.

1. Create a ServiceAccount named `ledger-app` in the namespace.
2. Make the Pods of Deployment `ledger` run under `ledger-app`.
3. The `cache` Pods never talk to the Kubernetes API. Make sure no ServiceAccount token is mounted into them any more.

When you finish, both Deployments must have 2 ready replicas again.

## Hints

### Hint

`kubectl create serviceaccount <name>` creates one. A Pod chooses its ServiceAccount with `spec.serviceAccountName`. In a Deployment that field is in the Pod template, and changing it starts a rollout.

### Hint

`kubectl set serviceaccount deployment/<name> <serviceaccount>` changes the template without an editor. Look at the result with `kubectl get pods -o custom-columns=NAME:.metadata.name,SA:.spec.serviceAccountName`.

### Hint

The token is mounted because `automountServiceAccountToken` defaults to true. Set `automountServiceAccountToken: false` in the Pod template of `cache` (under `spec.template.spec`, next to `containers`). `kubectl explain pod.spec.automountServiceAccountToken` shows the field.

## Checks

- ServiceAccount ledger-app exists in namespace env-sa-01
- Deployment ledger has 2 ready replicas and all its Pods run under ServiceAccount ledger-app
- Deployment cache has 2 ready replicas and none of its Pods has a ServiceAccount token mount
- Inside a cache Pod the directory /var/run/secrets/kubernetes.io/serviceaccount does not exist

## Solution

```bash
k -n env-sa-01 create serviceaccount ledger-app
k -n env-sa-01 set serviceaccount deployment/ledger ledger-app

k -n env-sa-01 patch deployment cache -p '{"spec":{"template":{"spec":{"automountServiceAccountToken":false}}}}'

k -n env-sa-01 rollout status deployment/ledger
k -n env-sa-01 rollout status deployment/cache
k -n env-sa-01 get pods -o custom-columns=NAME:.metadata.name,SA:.spec.serviceAccountName
k -n env-sa-01 exec deploy/cache -- ls /var/run/secrets/kubernetes.io/serviceaccount    # No such file or directory
```

Why it works: a Pod's identity towards the API server is the ServiceAccount named in `spec.serviceAccountName`. The field cannot be changed on a running Pod, but it can in a Deployment's Pod template, and the Deployment then replaces its Pods. By default the kubelet mounts a short-lived token for that ServiceAccount at `/var/run/secrets/kubernetes.io/serviceaccount`. With `automountServiceAccountToken: false` in the Pod spec that volume is not added, so a process that is broken into finds no credential for the API. The same switch exists on the ServiceAccount object, where it applies to every Pod that uses the account and does not set the field itself.
