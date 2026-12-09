---
id: env-secrets-02
title: Two keys of a Secret as read-only files
domain: environment
competency: env-secrets
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Distribute credentials securely using Secrets
    url: https://kubernetes.io/docs/tasks/inject-data-application/distribute-credentials-secure/
  - label: Secrets
    url: https://kubernetes.io/docs/concepts/configuration/secret/
---

## Task

In namespace `env-secrets-02` the Secret `ledger-db` has three keys: `username`, `password` and `admin-password`.

Create a Pod named `gateway` with the image `nginx:1.27` that mounts this Secret as a volume at `/etc/ledger`:

- the key `username` appears as the file `/etc/ledger/db-user`,
- the key `password` appears as the file `/etc/ledger/db-pass`,
- the key `admin-password` does not appear in the container at all,
- the default file mode of the volume is `0400`, so that only the owner can read the files.

Do not change the Secret.

## Hints

### Hint

Generate the Pod with `kubectl run gateway --image=nginx:1.27 --dry-run=client -o yaml > gateway.yaml`. A Secret volume needs an entry under `spec.volumes` with `secret.secretName`, and a `volumeMounts` entry in the container with the same `name`.

### Hint

Without `items`, every key becomes a file named like the key. With `items`, only the listed keys are projected, each under the `path` you choose. `kubectl explain pod.spec.volumes.secret` lists `items` and `defaultMode`.

### Hint

Write `defaultMode: 0400` in YAML. The leading zero makes it an octal number, and the API stores it in decimal, so `kubectl get pod gateway -o yaml` shows `256`. Writing `400` without the zero gives a different mode.

## Checks

- Pod gateway is Running
- Pod gateway has a volume from Secret ledger-db
- The volume is mounted at /etc/ledger and shows only the files db-pass and db-user
- File /etc/ledger/db-user holds the value of key username
- File /etc/ledger/db-pass holds the value of key password
- The Secret volume has defaultMode 0400, which the API shows as 256

## Solution

```bash
k -n env-secrets-02 describe secret ledger-db        # key names and sizes, no values
k -n env-secrets-02 run gateway --image=nginx:1.27 --dry-run=client -o yaml > gateway.yaml
vim gateway.yaml
```

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: gateway
  namespace: env-secrets-02
spec:
  containers:
  - name: gateway
    image: nginx:1.27
    volumeMounts:
    - name: db
      mountPath: /etc/ledger
      readOnly: true
  volumes:
  - name: db
    secret:
      secretName: ledger-db
      defaultMode: 0400
      items:
      - key: username
        path: db-user
      - key: password
        path: db-pass
```

```bash
k apply -f gateway.yaml
k -n env-secrets-02 get pod gateway
k -n env-secrets-02 exec gateway -- ls -lL /etc/ledger       # -r-------- db-pass, db-user
k -n env-secrets-02 exec gateway -- cat /etc/ledger/db-user
k -n env-secrets-02 get pod gateway -o jsonpath='{.spec.volumes[*].secret.defaultMode}'   # 256
```

Why it works: a Secret volume writes each projected key as a file whose content is the decoded value. `items` limits the projection to the listed keys and renames them through `path`, so `admin-password` never reaches the container. `defaultMode` sets the permission bits of every file in the volume; the default is `0644`. YAML reads `0400` as octal, and JSON has no octal numbers, so the stored object and any jsonpath output show the same value in decimal: 256. Note the field names: a Secret volume uses `secretName`, a ConfigMap volume uses `name`.
