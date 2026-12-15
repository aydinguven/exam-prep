---
id: env-secrets
title: Create and consume Secrets
domain: environment
competency: env-secrets
order: 6
minutes: 20
---

## The idea

A **Secret** is the sibling of a ConfigMap for sensitive values: passwords, tokens, TLS keys, registry credentials. It is a namespaced key/value object, and a Pod consumes it the same two ways, as environment variables or as files in a volume.

The difference is in how it is handled, not in how well it is hidden. Values are stored **base64-encoded**, which is an encoding that anyone can reverse, not encryption. A Secret is protected by RBAC (who may read Secrets in the namespace) and, if the cluster administrator set it up, by encryption at rest. `kubectl describe secret` shows only the size of each value.

## Create one

```bash
kubectl create secret generic db-login --from-literal=username=shop --from-literal=password=S3cr3t-pw
kubectl create secret generic deploy-key --from-file=id_ed25519           # key = file name
kubectl create secret tls shop-tls --cert=shop.crt --key=shop.key
kubectl create secret docker-registry regcred --docker-server=registry.example.com \
  --docker-username=ci --docker-password=t0ken
```

Put a literal in single quotes when it contains characters the shell treats specially, such as `$`, `!`, `*` or a backslash: `--from-literal=password='S3cr$t!'`. Without the quotes the shell changes the value before kubectl sees it, and the Secret is stored wrong without any error. `--from-env-file=db.env` makes one key per `KEY=value` line, as for a ConfigMap.

The word after `secret` is required and decides the type:

| Subcommand | Type | Keys |
|---|---|---|
| `generic` | `Opaque` | Any you like |
| `tls` | `kubernetes.io/tls` | `tls.crt`, `tls.key` |
| `docker-registry` | `kubernetes.io/dockerconfigjson` | `.dockerconfigjson` |

Other types, such as `kubernetes.io/basic-auth` (`username`, `password`) and `kubernetes.io/ssh-auth` (`ssh-privatekey`), are made with `kubectl create secret generic --type=...`.

## data, stringData and reading a value back

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: db-login
type: Opaque
data:
  password: UzNjcjN0LXB3        # base64 of S3cr3t-pw
stringData:
  username: shop                # plain text; the API server encodes it
```

`data` takes base64 only. `stringData` takes plain text and is merged into `data` when the object is saved, so you never see it again in `kubectl get -o yaml`. When you encode by hand, use `echo -n 'S3cr3t-pw' | base64`. Without `-n` a newline becomes part of the password.

```bash
kubectl get secret db-login -o yaml                                        # base64 values
kubectl get secret db-login -o jsonpath='{.data.password}' | base64 -d; echo
kubectl get secret shop-tls -o jsonpath='{.data.tls\.crt}' | base64 -d     # escape dots in a key
```

## Consume it in a Pod

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: shop
spec:
  imagePullSecrets:
  - name: regcred                  # credentials the kubelet uses to pull the image
  containers:
  - name: shop
    image: nginx:1.27
    env:
    - name: DB_PASSWORD            # one key, under a name you choose
      valueFrom:
        secretKeyRef:
          name: db-login
          key: password
    envFrom:
    - secretRef:                   # every key becomes a variable
        name: db-login
    volumeMounts:
    - name: login
      mountPath: /etc/db
      readOnly: true
  volumes:
  - name: login
    secret:
      secretName: db-login         # secretName here; a configMap volume uses name
      defaultMode: 0400            # file permissions; the default is 0644
      items:                       # optional: only these keys
      - key: password
        path: db-password          # file /etc/db/db-password
```

The container sees decoded values: `printenv DB_PASSWORD` and `cat /etc/db/db-password` print plain text. Without `items` every key becomes a file named like the key.

`defaultMode: 0400` is octal in YAML. The API stores numbers in decimal, so `kubectl get pod -o yaml` and jsonpath show `256`. In JSON you have to write `256` yourself.

Fastest route: `kubectl run shop --image=nginx:1.27 --dry-run=client -o yaml > pod.yaml` and add the blocks. For a Deployment, `kubectl set env deployment/web --from=secret/db-login` adds one `secretKeyRef` variable per key, named after the key in upper case.

What follows a change is the same as for ConfigMaps: variables are fixed at container start (`kubectl rollout restart`), volume files are refreshed by the kubelet after a short delay, and `subPath` mounts never are.

## Image pull Secrets

A private registry needs credentials at pull time. Put them in a `docker-registry` Secret and name it in `spec.imagePullSecrets` of the Pod (in a Deployment: `spec.template.spec.imagePullSecrets`), as above. To avoid repeating that in every Pod, attach the Secret to the ServiceAccount the Pods run as:

```bash
kubectl patch serviceaccount default -p '{"imagePullSecrets":[{"name":"regcred"}]}'
```

Pods created afterwards with that ServiceAccount get the entry automatically. Existing Pods do not.

A Secret takes the same two extras as a ConfigMap: `immutable: true` at the top level makes it read-only, and `optional: true` on a `secretKeyRef`, a `secretRef` or a `secret` volume lets the Pod start without it.

## What belongs in a manifest

- Reference a Secret (`secretKeyRef`, `secretRef`, a `secret` volume). Never write the value into `env.value`, `args`, a ConfigMap or the image: anyone who may look at the Pod, the ConfigMap or the image can read it there.
- A Secret manifest with `data` is as readable as plain text. Do not commit or share it. Create Secrets with `kubectl create secret` and keep only the references in the workload manifests.
- Give a Secret only to the container that needs it. Prefer a read-only volume with a tight `defaultMode` for keys and certificates.

## When it goes wrong

| Symptom | Cause | Fix |
|---|---|---|
| Pod status `CreateContainerConfigError` | Secret or key named under `env` or `envFrom` is missing | `kubectl describe pod` names it. Create it or correct the reference. |
| Pod stuck in `ContainerCreating`, event `MountVolume.SetUp failed` | Secret of a volume is missing | Create it. The kubelet retries. |
| `ErrImagePull` with an authorization error | No or wrong `imagePullSecrets` | Create the `docker-registry` Secret in the Pod's namespace and reference it. |
| Application rejects the password | Trailing newline from `echo` without `-n` | Recreate with `--from-literal` |

## Exam traps

- `kubectl create secret` needs the type word: `generic`, `tls` or `docker-registry`.
- Plain text under `data` gives a decoding error. Use `stringData`, or encode with `echo -n`.
- Field names differ from ConfigMaps: `secretKeyRef`, `secretRef`, and `secret.secretName` in a volume.
- `defaultMode: 400` without the leading zero is decimal 400, a different mode.
- The Secret must be in the Pod's namespace. Remember `-n`.
- `kubectl edit secret` shows base64. To change a value it is quicker to recreate: `kubectl create secret generic db-login --from-literal=password=new --dry-run=client -o yaml | kubectl apply -f -`.

## Find it in the docs

- [Secrets](https://kubernetes.io/docs/concepts/configuration/secret/)
- [Managing Secrets using kubectl](https://kubernetes.io/docs/tasks/configmap-secret/managing-secret-using-kubectl/)
- [Distribute credentials securely using Secrets](https://kubernetes.io/docs/tasks/inject-data-application/distribute-credentials-secure/)
- [Pull an image from a private registry](https://kubernetes.io/docs/tasks/configure-pod-container/pull-image-private-registry/)
- [Good practices for Kubernetes Secrets](https://kubernetes.io/docs/concepts/security/secrets-good-practices/)

## Try it

```bash
kubectl create namespace try-secrets
kubectl -n try-secrets create secret generic demo --from-literal=password=abc123
kubectl -n try-secrets describe secret demo                  # sizes only
kubectl -n try-secrets get secret demo -o yaml               # base64, not encrypted
kubectl -n try-secrets get secret demo -o jsonpath='{.data.password}' | base64 -d; echo
kubectl -n try-secrets create deployment web --image=nginx:1.27
kubectl -n try-secrets set env deployment/web --from=secret/demo --prefix=DB_
kubectl -n try-secrets rollout status deployment/web
kubectl -n try-secrets exec deploy/web -- printenv DB_PASSWORD
kubectl delete namespace try-secrets
```

Then do the tasks for this topic.
