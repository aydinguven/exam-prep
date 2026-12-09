---
id: env-security-03
title: Pods that refuse to start as root
domain: environment
competency: env-security
host: cp1
minutes: 7
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Configure a Security Context for a Pod or Container
    url: https://kubernetes.io/docs/tasks/configure-pod-container/security-context/
  - label: Debug Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/
---

## Task

Deployment `quote-api` in namespace `env-security-03` was rolled out with a stricter security setting. Since then none of its Pods starts: they are neither Running nor Ready.

Find the cause and fix the Deployment so that both replicas run and are Ready.

Rules:

- The setting `runAsNonRoot: true` is a company requirement. Do not remove it and do not set it to `false`.
- Do not change the image or the command. The server listens on port 8080 and does not need to be root.

## Hints

### Hint

`kubectl -n env-security-03 get pods` shows the status `CreateContainerConfigError`. The container was never created, so there are no logs. `kubectl -n env-security-03 describe pod <name>` gives the reason in the events at the bottom.

### Hint

The message is "container has runAsNonRoot and image will run as root". `runAsNonRoot` does not change the user. It only makes the kubelet check the user the container would start with, and the `busybox` image starts as UID 0.

### Hint

Tell Kubernetes which user to run as: `runAsUser` with any number other than 0, in the container's `securityContext` next to `runAsNonRoot` or in the Pod's. For example `kubectl -n env-security-03 edit deployment quote-api`.

## Checks

- 2 Pods of Deployment quote-api are Running and still have runAsNonRoot true in effect
- The process in container api runs as a user other than 0 (id -u)
- Deployment quote-api has 2 updated and ready replicas of busybox:1.36 running httpd

## Solution

```bash
k -n env-security-03 get pods                          # CreateContainerConfigError
k -n env-security-03 describe pod -l app=quote-api | grep -A3 Warning
# Error: container has runAsNonRoot and image will run as root

k -n env-security-03 patch deployment quote-api --type=json \
  -p '[{"op":"add","path":"/spec/template/spec/containers/0/securityContext/runAsUser","value":10001}]'

k -n env-security-03 rollout status deployment/quote-api
k -n env-security-03 exec deploy/quote-api -- id -u    # 10001
```

Why it works: `runAsNonRoot: true` is a check, not a setting. Before the kubelet creates the container it looks at the user the process would get. With no `runAsUser` in the spec, that is the user of the image, and `busybox` has none configured, which means root, so the kubelet refuses with `CreateContainerConfigError`. `runAsUser: 10001` gives the process a numeric non-root UID, the check passes, and `httpd` runs fine because port 8080 needs no privilege. Setting `runAsUser: 0` would fail the same check, and an image whose user is a name instead of a number (`USER app`) fails it too, because the kubelet cannot prove that a name is not root.
