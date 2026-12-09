---
id: env-authz-03
title: A Pod that admission refuses
domain: environment
competency: env-authz
host: cp1
minutes: 9
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Pod Security Standards
    url: https://kubernetes.io/docs/concepts/security/pod-security-standards/
  - label: Pod Security Admission
    url: https://kubernetes.io/docs/concepts/security/pod-security-admission/
  - label: Configure a security context for a Pod or container
    url: https://kubernetes.io/docs/tasks/configure-pod-container/security-context/
---

## Task

The manifest `/opt/ckad/env-authz-03/pod.yaml` on `cp1` describes a Pod named `ticker` for namespace `env-authz-03`. When you try to create it, the API server refuses it.

Change the manifest so that the Pod is accepted, and create the Pod from it. The Pod must reach the state `Running`.

- Do not change the labels of the namespace.
- Keep the Pod's name, its container name `ticker`, the image `busybox:1.36` and the command `sleep 3600`.
- The file `/opt/ckad/env-authz-03/pod.yaml` must end up as the manifest the running Pod was created from.

## Hints

### Hint

Try it: `kubectl apply -f /opt/ckad/env-authz-03/pod.yaml`. The error lists every reason, each with the field that must be set. `kubectl get namespace env-authz-03 --show-labels` shows which Pod Security Standard the namespace enforces.

### Hint

The `restricted` level wants four things: `runAsNonRoot: true`, `allowPrivilegeEscalation: false`, all capabilities dropped (`capabilities.drop: ["ALL"]`) and a seccomp profile of type `RuntimeDefault`. The first and the last may be set once for the Pod under `spec.securityContext`; the other two exist only in the container's `securityContext`.

### Hint

Admission is not the last hurdle. The busybox image starts as root, so with `runAsNonRoot: true` alone the Pod is accepted and then hangs in `CreateContainerConfigError`. Give it a user that is not root, for example `runAsUser: 1000` in place of `runAsUser: 0`.

## Checks

- Namespace env-authz-03 still enforces the restricted Pod Security Standard and Pod ticker exists in it
- Pod ticker is Running and its container is ready
- Pod ticker runs image busybox:1.36 with the command sleep 3600
- The manifest /opt/ckad/env-authz-03/pod.yaml is accepted by the API server for namespace env-authz-03

## Solution

```bash
cd /opt/ckad/env-authz-03
k apply -f pod.yaml
# Error from server (Forbidden): ... violates PodSecurity "restricted:latest":
#   allowPrivilegeEscalation != false, unrestricted capabilities, runAsNonRoot != true,
#   runAsUser=0, seccompProfile
k get namespace env-authz-03 --show-labels      # pod-security.kubernetes.io/enforce=restricted
vim pod.yaml
```

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: ticker
  namespace: env-authz-03
  labels:
    app: ticker
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
    seccompProfile:
      type: RuntimeDefault
  containers:
  - name: ticker
    image: busybox:1.36
    command: ["sleep", "3600"]
    securityContext:
      allowPrivilegeEscalation: false
      capabilities:
        drop: ["ALL"]
```

```bash
k apply -f pod.yaml
k -n env-authz-03 get pod ticker                # Running
```

Why it works: the label `pod-security.kubernetes.io/enforce=restricted` makes the built-in Pod Security admission controller check every new Pod in the namespace against the `restricted` standard and reject the ones that do not meet it. The request was authenticated and authorized; it was the content of the Pod that was refused, which is why the message names a policy and the fields instead of a user and a verb. The standard asks for a container that cannot gain privileges, has no Linux capabilities, uses the runtime's default seccomp filter and does not run as root. `runAsNonRoot: true` only promises that; the kubelet verifies it when it starts the container, so an image whose default user is root also needs a numeric `runAsUser` other than 0. `sleep` needs no privileges, so the Pod runs unchanged as user 1000.
