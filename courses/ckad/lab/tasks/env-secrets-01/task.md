---
id: env-secrets-01
title: A password from a Secret into one variable
domain: environment
competency: env-secrets
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Distribute credentials securely using Secrets
    url: https://kubernetes.io/docs/tasks/inject-data-application/distribute-credentials-secure/
  - label: Managing Secrets using kubectl
    url: https://kubernetes.io/docs/tasks/configmap-secret/managing-secret-using-kubectl/
  - label: Secrets
    url: https://kubernetes.io/docs/concepts/configuration/secret/
---

## Task

Work in namespace `env-secrets-01`.

1. Create a generic Secret named `mail-credentials` with two keys:
   - `username` with the value `notifier`
   - `password` with the value `Xk7pLm2q9`
2. Create a Pod named `mailer` with the image `nginx:1.27`. Its container must have the environment variable `SMTP_PASSWORD`, whose value is read from the key `password` of the Secret `mail-credentials`. The password must not be written into the Pod manifest.

## Hints

### Hint

`kubectl create secret generic <name> --from-literal=<key>=<value>` creates the Secret and does the base64 encoding for you. Repeat `--from-literal` for each key.

### Hint

Generate the Pod with `kubectl run mailer --image=nginx:1.27 --dry-run=client -o yaml > mailer.yaml` and add an `env` entry to the container. The variable name `SMTP_PASSWORD` is different from the key `password`, so the entry needs `valueFrom`.

### Hint

Under `valueFrom` use `secretKeyRef` with `name` (the Secret) and `key`. `kubectl explain pod.spec.containers.env.valueFrom.secretKeyRef` shows the fields. Verify with `kubectl exec mailer -- printenv SMTP_PASSWORD`.

## Checks

- Secret mail-credentials is of type Opaque
- Secret mail-credentials holds the username notifier
- Secret mail-credentials holds the password Xk7pLm2q9, 9 characters with no newline at the end
- Pod mailer is Running
- The container of Pod mailer has SMTP_PASSWORD=Xk7pLm2q9
- SMTP_PASSWORD is read from key password of Secret mail-credentials

## Solution

```bash
k -n env-secrets-01 create secret generic mail-credentials \
  --from-literal=username=notifier --from-literal=password=Xk7pLm2q9
k -n env-secrets-01 get secret mail-credentials -o jsonpath='{.data.password}' | base64 -d; echo

k -n env-secrets-01 run mailer --image=nginx:1.27 --dry-run=client -o yaml > mailer.yaml
vim mailer.yaml
```

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: mailer
  namespace: env-secrets-01
spec:
  containers:
  - name: mailer
    image: nginx:1.27
    env:
    - name: SMTP_PASSWORD
      valueFrom:
        secretKeyRef:
          name: mail-credentials
          key: password
```

```bash
k apply -f mailer.yaml
k -n env-secrets-01 get pod mailer
k -n env-secrets-01 exec mailer -- printenv SMTP_PASSWORD
```

Why it works: `kubectl create secret generic` makes a Secret of type `Opaque` and stores each value base64-encoded under `data`. `secretKeyRef` makes the kubelet read one key of the Secret when it starts the container, decode it, and place the plain value in the variable you named. The manifest only names the Secret and the key, so it can be stored in Git without leaking the password. If you write the Secret as YAML yourself, encode with `echo -n 'Xk7pLm2q9' | base64`: without `-n` a newline becomes part of the password, which is what the length check catches.
