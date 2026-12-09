---
id: ma-01
title: ConfigMap and Secret values as environment variables
domain: environment
competency: env-config
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Configure a Pod to use a ConfigMap
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/
  - label: Distribute credentials securely using Secrets
    url: https://kubernetes.io/docs/tasks/inject-data-application/distribute-credentials-secure/
---

## Task

In namespace `ma-01`, Deployment `catalog` runs 2 replicas with one container named `catalog`.

1. Create a ConfigMap named `catalog-config` with the keys `STORE_REGION=north` and `SHELF_COUNT=24`.
2. Create a Secret named `catalog-db` with the keys `DB_USER=reader` and `DB_PASSWORD=p4ges-and-ink`.
3. Change Deployment `catalog` so that container `catalog` gets:
   - the environment variable `REGION` from key `STORE_REGION` of ConfigMap `catalog-config`
   - the environment variable `DB_PASS` from key `DB_PASSWORD` of Secret `catalog-db`

The values must be referenced from the ConfigMap and the Secret, not typed into the Deployment. Both replicas must be running with the new variables.

## Hints

### Hint

`kubectl create configmap` and `kubectl create secret generic` both take `--from-literal=key=value`, once per key.

### Hint

The variable names differ from the key names, so `envFrom` does not fit. Each variable needs its own entry under `env` with `valueFrom`. `kubectl explain deployment.spec.template.spec.containers.env.valueFrom` lists the two reference types.

### Hint

Use `kubectl -n ma-01 edit deployment catalog` and add `env` entries with `valueFrom.configMapKeyRef` (name `catalog-config`, key `STORE_REGION`) and `valueFrom.secretKeyRef` (name `catalog-db`, key `DB_PASSWORD`). Verify with `kubectl -n ma-01 exec deploy/catalog -- env`.

## Checks

- ConfigMap catalog-config holds STORE_REGION=north and SHELF_COUNT=24
- Secret catalog-db holds DB_USER=reader and DB_PASSWORD=p4ges-and-ink
- Container catalog takes REGION from key STORE_REGION of ConfigMap catalog-config
- Container catalog takes DB_PASS from key DB_PASSWORD of Secret catalog-db
- Both replicas of Deployment catalog are updated and ready with REGION=north in the container
- A running container has DB_PASS=p4ges-and-ink

## Solution

```bash
k -n ma-01 create configmap catalog-config --from-literal=STORE_REGION=north --from-literal=SHELF_COUNT=24
k -n ma-01 create secret generic catalog-db --from-literal=DB_USER=reader --from-literal=DB_PASSWORD=p4ges-and-ink
k -n ma-01 edit deployment catalog
```

Add this to container `catalog`:

```yaml
        env:
        - name: REGION
          valueFrom:
            configMapKeyRef:
              name: catalog-config
              key: STORE_REGION
        - name: DB_PASS
          valueFrom:
            secretKeyRef:
              name: catalog-db
              key: DB_PASSWORD
```

```bash
k -n ma-01 rollout status deployment/catalog
k -n ma-01 exec deploy/catalog -- env | grep -E 'REGION|DB_PASS'
```

Why it works: `configMapKeyRef` and `secretKeyRef` tell the kubelet to read one key of the named object when it starts the container and to put the value into the variable named by `name`, so the variable name and the key name can differ. The Deployment stores only the reference. Changing `env` changes the Pod template, which starts a rolling update, so both replicas are replaced by Pods that have the variables. Environment variables are read once at container start: a later change to the ConfigMap or Secret needs a new rollout to become visible.
