---
id: obs-debug-02
title: Pods that cannot be configured
domain: observability
competency: obs-debug
host: cp1
minutes: 7
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Debug Pods
    url: https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/
  - label: ConfigMaps
    url: https://kubernetes.io/docs/concepts/configuration/configmap/
  - label: Configure a Pod to use a ConfigMap
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/
---

## Task

In namespace `obs-debug-02`, Deployment `mailer` should run 2 Pods, but no container ever starts. The application reads its settings from the environment variables `SMTP_HOST` and `SMTP_PORT`, which come from the ConfigMap `mailer-settings`.

Find the cause and fix it so that both Pods are ready and the container has both variables with the values stored in the ConfigMap.

The ConfigMap `mailer-settings` is correct and is used by other teams: do not change it. Keep the image and the container name `mailer`.

## Hints

### Hint

`kubectl -n obs-debug-02 get pods` shows a status that is neither `Pending` nor `CrashLoopBackOff`. A container that was never created has no log. The explanation is in the events at the bottom of `kubectl -n obs-debug-02 describe pod <pod>`.

### Hint

The event names a key that the kubelet could not find in the ConfigMap. Compare it with the keys that are really there: `kubectl -n obs-debug-02 describe configmap mailer-settings`.

### Hint

The Deployment asks for the key `SMTP-PORT`, the ConfigMap has `SMTP_PORT`. Correct `key:` under the `SMTP_PORT` variable with `kubectl -n obs-debug-02 edit deployment mailer`.

## Checks

- Deployment mailer has 2 of 2 replicas updated and ready, still with image busybox:1.36
- The container of a mailer Pod has SMTP_HOST=smtp.internal.example and SMTP_PORT=2525
- The Pods are ready while ConfigMap mailer-settings still has exactly its two original entries

## Solution

```bash
k -n obs-debug-02 get pods                               # CreateContainerConfigError
k -n obs-debug-02 describe pod -l app=mailer | tail -n 8
# Error: couldn't find key SMTP-PORT in ConfigMap obs-debug-02/mailer-settings
k -n obs-debug-02 describe configmap mailer-settings     # SMTP_HOST, SMTP_PORT

k -n obs-debug-02 edit deployment mailer                 # key: SMTP-PORT  ->  key: SMTP_PORT
# or without an editor:
k -n obs-debug-02 patch deployment mailer --type=json \
  -p '[{"op":"replace","path":"/spec/template/spec/containers/0/env/1/valueFrom/configMapKeyRef/key","value":"SMTP_PORT"}]'

k -n obs-debug-02 rollout status deployment/mailer
k -n obs-debug-02 exec deploy/mailer -- printenv SMTP_HOST SMTP_PORT
```

Why it works: before the kubelet starts a container it collects everything the container spec refers to. A variable taken from a ConfigMap or Secret that does not exist, or from a key that does not exist in it, stops that step, and the Pod stays in `CreateContainerConfigError` with the image already pulled and nothing running. That is why `kubectl logs` has nothing to show and `describe` has the answer. The reference was one character off (`-` instead of `_`). Correcting it in the Pod template makes the Deployment roll out new Pods whose environment can be built. Loading the whole ConfigMap with `envFrom` would give the container the same two variables and is an equally valid fix.
