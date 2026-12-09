---
id: xa-11
title: Feed a Pod from a ConfigMap and a Secret
domain: workloads
competency: work-config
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

Work in namespace `xa-11`.

1. Create a ConfigMap named `app-config` with the keys `APP_MODE=production` and `LOG_LEVEL=info`.
2. Create a Secret named `app-secret` with the keys `DB_USER=app` and `DB_PASSWORD=Xa11-s3cret`.
3. Create a Pod named `consumer` with image `busybox:1.36` that runs `sleep 3600` and:
   - has every key of ConfigMap `app-config` as an environment variable of the same name
   - has Secret `app-secret` mounted as a read-only volume at `/etc/app-secret`, one file per key

## Hints

### Hint

Both objects can be made imperatively: `kubectl create configmap <name> --from-literal=key=value ...` and `kubectl create secret generic <name> --from-literal=key=value ...`.

### Hint

Generate the Pod skeleton with `kubectl run consumer --image=busybox:1.36 --dry-run=client -o yaml -- sleep 3600 > pod.yaml` and add the rest by hand. All keys of a ConfigMap become variables with `envFrom` and `configMapRef`.

### Hint

A Secret volume needs an entry under `spec.volumes` (`secret.secretName`) and a matching `volumeMounts` entry in the container with `mountPath` and `readOnly: true`. Verify with `kubectl -n xa-11 exec consumer -- env` and `kubectl -n xa-11 exec consumer -- ls /etc/app-secret`.

## Checks

- ConfigMap app-config holds APP_MODE=production and LOG_LEVEL=info
- Secret app-secret holds DB_USER=app and DB_PASSWORD=Xa11-s3cret
- Pod consumer is Running with image busybox:1.36
- The container has the environment variables APP_MODE=production and LOG_LEVEL=info
- The file /etc/app-secret/DB_PASSWORD in the container holds the password

## Solution

```bash
k -n xa-11 create configmap app-config --from-literal=APP_MODE=production --from-literal=LOG_LEVEL=info
k -n xa-11 create secret generic app-secret --from-literal=DB_USER=app --from-literal=DB_PASSWORD=Xa11-s3cret

k -n xa-11 run consumer --image=busybox:1.36 --dry-run=client -o yaml -- sleep 3600 > pod.yaml
vim pod.yaml
```

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: consumer
  namespace: xa-11
spec:
  containers:
    - name: consumer
      image: busybox:1.36
      args: ["sleep", "3600"]
      envFrom:
        - configMapRef:
            name: app-config
      volumeMounts:
        - name: secret
          mountPath: /etc/app-secret
          readOnly: true
  volumes:
    - name: secret
      secret:
        secretName: app-secret
```

```bash
k apply -f pod.yaml
k -n xa-11 exec consumer -- env | grep -E 'APP_MODE|LOG_LEVEL'
k -n xa-11 exec consumer -- cat /etc/app-secret/DB_PASSWORD
```

Why it works: ConfigMaps and Secrets keep configuration outside the image. `envFrom` with a `configMapRef` turns every key of the ConfigMap into an environment variable when the container starts. A `secret` volume makes the kubelet write one file per key into the mount path, with the decoded value as content. Values in a Secret are stored base64-encoded, but `--from-literal` takes the plain text and encodes it for you. Environment variables are fixed at container start, while mounted files are refreshed when the Secret changes.
