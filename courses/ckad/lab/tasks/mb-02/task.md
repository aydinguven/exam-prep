---
id: mb-02
title: Give a Deployment its database credentials
domain: environment
competency: env-secrets
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Secrets
    url: https://kubernetes.io/docs/concepts/configuration/secret/
  - label: Distribute credentials securely using Secrets
    url: https://kubernetes.io/docs/tasks/inject-data-application/distribute-credentials-secure/
---

## Task

In namespace `mb-02`, Deployment `billing-api` (container `api`) needs database credentials.

1. Create a Secret named `billing-db` with the keys `DB_USER` = `billing` and `DB_PASSWORD` = `p4rcel-7731`.
2. Mount the Secret into container `api` as a volume at `/etc/billing/db`. Set the default file mode of the volume to `0400`.
3. Give container `api` the environment variable `DATABASE_PASSWORD`, taken from key `DB_PASSWORD` of the Secret.

When you finish, both replicas must run with these changes.

## Hints

### Hint

`kubectl create secret generic <name> --from-literal=KEY=value` takes the flag once per key. The Deployment is changed fastest with `kubectl -n mb-02 edit deployment billing-api`.

### Hint

A Secret volume needs two entries in the Pod template: one under `spec.template.spec.volumes` (with `secret.secretName`) and one under the container's `volumeMounts` with the same volume name. The file mode belongs to the volume, not to the mount: `kubectl explain pod.spec.volumes.secret`.

### Hint

The mode field is `defaultMode: 0400` under `secret`. A single key becomes an environment variable with `env[].valueFrom.secretKeyRef` (`name` is the Secret, `key` is the key). `kubectl get -o yaml` and `-o jsonpath` show the mode as the decimal number `256`, which is the same value.

## Checks

- Secret billing-db holds DB_USER=billing and DB_PASSWORD=p4rcel-7731
- Deployment billing-api mounts Secret billing-db at /etc/billing/db in container api with defaultMode 0400
- Container api gets DATABASE_PASSWORD from key DB_PASSWORD of Secret billing-db
- Both replicas are updated and ready, and a Pod sees the file DB_USER with mode 400 and the variable

## Solution

```bash
k -n mb-02 create secret generic billing-db \
  --from-literal=DB_USER=billing --from-literal=DB_PASSWORD=p4rcel-7731
k -n mb-02 edit deployment billing-api
```

In the editor, make the Pod template (`spec.template`) look like this:

```yaml
spec:
  containers:
  - name: api
    image: nginx:1.27
    ports:
    - containerPort: 80
    env:
    - name: DATABASE_PASSWORD
      valueFrom:
        secretKeyRef:
          name: billing-db
          key: DB_PASSWORD
    volumeMounts:
    - name: db-credentials
      mountPath: /etc/billing/db
      readOnly: true
  volumes:
  - name: db-credentials
    secret:
      secretName: billing-db
      defaultMode: 0400
```

```bash
k -n mb-02 rollout status deployment/billing-api
k -n mb-02 exec deploy/billing-api -- ls -lL /etc/billing/db
k -n mb-02 exec deploy/billing-api -- printenv DATABASE_PASSWORD
```

Why it works: a Secret volume turns every key into a file named after the key, and `defaultMode` sets the permission bits of those files (`0400` is read-only for the owner). The number is octal in YAML and is stored as decimal `256`. `secretKeyRef` copies one key into an environment variable when the container starts. Both changes are in the Pod template, so the Deployment replaces its Pods with new ones. Later changes to the Secret reach the mounted files, but an environment variable keeps its value until the Pod is replaced.
