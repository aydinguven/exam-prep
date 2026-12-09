---
id: work-config-02
title: Pods stuck because of their configuration
domain: workloads
competency: work-config
host: cp1
minutes: 8
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: ConfigMaps
    url: https://kubernetes.io/docs/concepts/configuration/configmap/
  - label: Configure a Pod to use a ConfigMap
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/
---

## Task

In namespace `work-config-02` the Deployment `web` should run 2 replicas, but none of its Pods starts.

Find the cause and fix it. When you finish:

- both replicas are ready,
- the container has the environment variable `APP_MODE` with the value `production`, still taken from the ConfigMap `web-settings`,
- the container still has `LOG_LEVEL=info`.

## Hints

### Hint

`kubectl -n work-config-02 get pods` shows a status that is not `ImagePullBackOff` and not `CrashLoopBackOff`. `kubectl describe pod <name>` and read the Events at the bottom: they name the exact object and key that is missing.

### Hint

Compare what the Deployment asks for with what the ConfigMap has: `kubectl -n work-config-02 get deploy web -o yaml | grep -B2 -A6 configMapKeyRef` and `kubectl -n work-config-02 describe configmap web-settings`.

### Hint

The Deployment reads a key that does not exist in the ConfigMap. Either point the Deployment at the key that holds `production`, or add the missing key to the ConfigMap.

## Checks

- Deployment web has 2 ready replicas
- Container has APP_MODE=production
- Container still has LOG_LEVEL=info
- APP_MODE is still read from ConfigMap web-settings

## Solution

```bash
k -n work-config-02 get pods                       # CreateContainerConfigError
k -n work-config-02 describe pod -l app=web | tail -5
# Error: couldn't find key app_mode in ConfigMap work-config-02/web-settings
k -n work-config-02 describe configmap web-settings # keys: log_level, mode

k -n work-config-02 edit deployment web             # change "key: app_mode" to "key: mode"
k -n work-config-02 rollout status deployment/web
k -n work-config-02 exec deploy/web -- printenv APP_MODE LOG_LEVEL
```

The same edit as one command:

```bash
k -n work-config-02 patch deployment web --type=json \
  -p='[{"op":"replace","path":"/spec/template/spec/containers/0/env/1/valueFrom/configMapKeyRef/key","value":"mode"}]'
```

Why it works: `CreateContainerConfigError` means the image is fine but the kubelet cannot build the container's configuration, almost always because a ConfigMap, a Secret or one of their keys does not exist. The Events of the Pod name the missing key. The ConfigMap stores the value under `mode`, the Deployment asked for `app_mode`. Fixing the reference changes the Pod template, so a new rollout starts. Adding a key `app_mode=production` to the ConfigMap also works: the kubelet retries the waiting Pods on its own within about a minute.
