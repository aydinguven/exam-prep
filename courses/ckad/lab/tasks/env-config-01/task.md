---
id: env-config-01
title: Feed a Deployment from a ConfigMap
domain: environment
competency: env-config
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Configure a Pod to use a ConfigMap
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/
  - label: ConfigMaps
    url: https://kubernetes.io/docs/concepts/configuration/configmap/
  - label: kubectl set env
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_set/kubectl_set_env/
---

## Task

In namespace `env-config-01` there is a Deployment named `checkout` with 2 replicas. Its only container is named `web` and runs `nginx:1.27`. The application is to get its settings from a ConfigMap.

1. Create a ConfigMap named `shop-settings` with three keys:
   - `currency` with the value `EUR`
   - `page_size` with the value `25`
   - `banner` with the value `winter-sale`
2. Give the container of Deployment `checkout` two environment variables whose values are read from that ConfigMap, not typed into the Deployment:
   - `CURRENCY`, read from the key `currency`
   - `PAGE_SIZE`, read from the key `page_size`

When you finish, both replicas must be ready and run with the two variables.

## Hints

### Hint

`kubectl create configmap <name> --from-literal=<key>=<value>` creates a ConfigMap without any YAML. Repeat `--from-literal` once per key. `kubectl describe configmap shop-settings` shows the result.

### Hint

The variable names (`CURRENCY`) are not the same as the keys (`currency`), so importing the whole ConfigMap with `envFrom` does not give the names asked for. Each variable needs its own entry under `env` with `valueFrom.configMapKeyRef`, which names the ConfigMap and the key. `kubectl explain deployment.spec.template.spec.containers.env.valueFrom.configMapKeyRef` shows the fields.

### Hint

`kubectl set env deployment/checkout --from=configmap/shop-settings --keys=currency,page_size` writes those `env` entries for you. It names each variable after its key in upper case. Check from inside a container with `kubectl exec deploy/checkout -- printenv CURRENCY PAGE_SIZE` after `kubectl rollout status deployment/checkout`.

## Checks

- ConfigMap shop-settings holds currency=EUR, page_size=25 and banner=winter-sale
- Deployment checkout reads CURRENCY from key currency of ConfigMap shop-settings
- Deployment checkout reads PAGE_SIZE from key page_size of ConfigMap shop-settings
- Both replicas are updated and ready, and a running container has CURRENCY=EUR
- A running container has PAGE_SIZE=25

## Solution

```bash
k -n env-config-01 create configmap shop-settings \
  --from-literal=currency=EUR --from-literal=page_size=25 --from-literal=banner=winter-sale

k -n env-config-01 set env deployment/checkout --from=configmap/shop-settings --keys=currency,page_size
k -n env-config-01 rollout status deployment/checkout
k -n env-config-01 exec deploy/checkout -- printenv CURRENCY PAGE_SIZE
```

`kubectl set env --from` writes the following into the Pod template. Typing it yourself with `kubectl edit deployment checkout` gives the same result:

```yaml
spec:
  template:
    spec:
      containers:
      - name: web
        image: nginx:1.27
        env:
        - name: CURRENCY
          valueFrom:
            configMapKeyRef:
              name: shop-settings
              key: currency
        - name: PAGE_SIZE
          valueFrom:
            configMapKeyRef:
              name: shop-settings
              key: page_size
```

Why it works: `configMapKeyRef` tells the kubelet to look up one key of one ConfigMap when it starts the container and to put the value into the variable you named, so the variable name and the key name are independent. `kubectl set env --from=configmap/...` creates one such entry per key and derives the variable name from the key by turning it into upper case, which is why `currency` becomes `CURRENCY`. Without `--keys` it would also add `BANNER`. Changing `env` changes the Pod template, so the Deployment rolls out new Pods; the old Pods never see the variables, because the environment of a container is fixed when it starts.
