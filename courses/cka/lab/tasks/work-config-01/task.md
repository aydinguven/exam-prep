---
id: work-config-01
title: ConfigMap as environment, Secret as files
domain: workloads
competency: work-config
host: cp1
minutes: 8
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Configure a Pod to use a ConfigMap
    url: https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/
  - label: Distribute credentials securely using Secrets
    url: https://kubernetes.io/docs/tasks/inject-data-application/distribute-credentials-secure/
---

## Task

Work in namespace `work-config-01`.

1. Create a ConfigMap named `app-config` with the keys `APP_COLOR=blue` and `APP_MODE=prod`.
2. Create a Secret named `db-creds` with the keys `username=admin` and `password=s3cr3t-pass`.
3. Create a Pod named `app` with image `nginx:1.27` in which:
   - every key of `app-config` is available as an environment variable of the same name,
   - the Secret `db-creds` is mounted as a volume at `/etc/db`, so that the file `/etc/db/password` contains the password.

## Hints

### Hint

Both objects can be created in one line each: `kubectl create configmap <name> --from-literal=key=value` and `kubectl create secret generic <name> --from-literal=key=value`. Repeat `--from-literal` for each key.

### Hint

Generate the Pod skeleton with `kubectl run app --image=nginx:1.27 --dry-run=client -o yaml > app.yaml` and edit it. `envFrom` with a `configMapRef` imports all keys at once.

### Hint

A Secret volume needs two parts: an entry under `spec.volumes` with `secret.secretName`, and an entry under the container's `volumeMounts` with the same `name` and `mountPath: /etc/db`. Each key becomes a file.

## Checks

- ConfigMap app-config holds APP_COLOR=blue and APP_MODE=prod
- Secret db-creds holds username admin and password s3cr3t-pass
- Pod app is Running
- Container has the environment variables APP_COLOR=blue and APP_MODE=prod
- Pod app mounts Secret db-creds as a volume
- File /etc/db/password in the container contains s3cr3t-pass

## Solution

```bash
k -n work-config-01 create configmap app-config --from-literal=APP_COLOR=blue --from-literal=APP_MODE=prod
k -n work-config-01 create secret generic db-creds --from-literal=username=admin --from-literal=password=s3cr3t-pass
k -n work-config-01 run app --image=nginx:1.27 --dry-run=client -o yaml > app.yaml
vim app.yaml
```

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: app
  namespace: work-config-01
spec:
  containers:
  - name: app
    image: nginx:1.27
    envFrom:
    - configMapRef:
        name: app-config
    volumeMounts:
    - name: db
      mountPath: /etc/db
      readOnly: true
  volumes:
  - name: db
    secret:
      secretName: db-creds
```

```bash
k apply -f app.yaml
k -n work-config-01 exec app -- printenv APP_COLOR APP_MODE
k -n work-config-01 exec app -- cat /etc/db/password
```

Why it works: `envFrom` copies every key of the ConfigMap into the container's environment when the container starts. A Secret volume turns each key into a file whose content is the decoded value, so the application reads plain text although `kubectl get secret -o yaml` shows base64. `--from-literal` does the base64 encoding for you; if you write the Secret as YAML by hand, encode with `echo -n`, otherwise a newline ends up in the password.
