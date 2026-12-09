---
id: mb-15
title: A Deployment that the namespace keeps rejecting
domain: environment
competency: env-authz
host: cp1
minutes: 8
difficulty: 3
kind: troubleshoot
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

In namespace `mb-15`, Deployment `manifest-sync` should run 2 replicas, but it has no Pods at all.

Find out why, and change the Deployment so that its Pods are admitted and both replicas become Ready.

- Do not change the labels of the namespace.
- Keep the container `sync`, its image `busybox:1.36` and its command.
- Do not create or change any other object.

## Hints

### Hint

With no Pods there is nothing to describe, so look one level up: `kubectl -n mb-15 describe replicaset` shows in its events why the Pods are not created. `kubectl get namespace mb-15 --show-labels` shows what the namespace enforces.

### Hint

The event names a Pod Security Standard and lists every field that the Pods must set. Some of these fields may be set once for the whole Pod in `spec.template.spec.securityContext`; others exist only in the container's `securityContext`. `kubectl explain` on both shows where each one lives.

### Hint

Once the Pods are admitted, check them again: `kubectl -n mb-15 get pods` and `describe pod`. The busybox image starts as root, and the Pod already promises `runAsNonRoot: true`, so the kubelet refuses to start the container until the Pod names a numeric user other than 0 with `runAsUser`.

## Checks

- Namespace mb-15 still enforces only the restricted standard, and a Pod made from the Deployment's template passes admission (server-side dry run)
- Deployment manifest-sync has 2 replicas, all updated and ready
- Container sync still runs busybox:1.36 with its original command, as a user other than root

## Solution

```bash
k -n mb-15 get deploy,rs,pods
k get namespace mb-15 --show-labels               # pod-security.kubernetes.io/enforce=restricted
k -n mb-15 describe replicaset | tail -n 4
# Error creating: pods "manifest-sync-..." is forbidden: violates PodSecurity "restricted:latest":
#   allowPrivilegeEscalation != false (...), unrestricted capabilities (...), seccompProfile (...)
k -n mb-15 edit deployment manifest-sync
```

In the editor, make the Pod template's `spec` look like this:

```yaml
spec:
  securityContext:
    runAsNonRoot: true
    runAsUser: 1000
    seccompProfile:
      type: RuntimeDefault
  containers:
  - name: sync
    image: busybox:1.36
    command: ["sh", "-c", "while true; do date; sleep 30; done"]
    securityContext:
      allowPrivilegeEscalation: false
      capabilities:
        drop: ["ALL"]
```

```bash
k -n mb-15 rollout status deployment/manifest-sync
k -n mb-15 exec deploy/manifest-sync -c sync -- id -u      # 1000
```

Why it works: the label `pod-security.kubernetes.io/enforce=restricted` makes the built-in Pod Security admission controller check every new Pod in the namespace. The Deployment and its ReplicaSet are not Pods, so they are accepted, and the refusal only shows up in the ReplicaSet's events when it tries to create Pods. The `restricted` standard wants a container that cannot gain privileges (`allowPrivilegeEscalation: false`), has no Linux capabilities (`drop: ["ALL"]`), uses the runtime's default seccomp filter and does not run as root (`runAsNonRoot: true`). Admission only reads the spec; `runAsNonRoot` is enforced by the kubelet when it starts the container, and an image whose default user is root fails with `CreateContainerConfigError` unless the Pod sets a numeric `runAsUser` other than 0. `date` and `sleep` need no privileges, so the container runs unchanged as user 1000. Changing the Pod template creates a new ReplicaSet, whose Pods now pass both steps.
