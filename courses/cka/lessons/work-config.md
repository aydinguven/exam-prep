---
id: work-config
title: ConfigMaps and Secrets
domain: workloads
competency: work-config
order: 2
minutes: 22
---

## The idea

An image should be the same in test and production; what differs is configuration. Kubernetes keeps configuration outside the image in two kinds of objects, both simple key/value stores that live in a namespace:

- a **ConfigMap** for ordinary settings,
- a **Secret** for sensitive values such as passwords, tokens and TLS keys.

A Pod can receive either one in two ways: as **environment variables** or as **files in a volume**. A Pod can only use ConfigMaps and Secrets from its own namespace.

A Secret is not encrypted. Its values are stored **base64-encoded**, which is an encoding anyone can reverse. The protection comes from RBAC (who may read Secrets) and, if the administrator set it up, encryption at rest in etcd.

## Create them imperatively

```bash
# ConfigMap from literals, from a file, from an env-file
kubectl create configmap app-config --from-literal=APP_COLOR=blue --from-literal=APP_MODE=prod
kubectl create configmap nginx-conf --from-file=nginx.conf            # key = file name
kubectl create configmap nginx-conf --from-file=site.conf=nginx.conf  # key = site.conf
kubectl create configmap app-env --from-env-file=app.env              # one key per line

# Secret: same flags, plus the type "generic"
kubectl create secret generic db-creds --from-literal=username=admin --from-literal=password=s3cr3t
kubectl create secret generic ssh-key --from-file=id_ed25519
kubectl create secret tls web-tls --cert=tls.crt --key=tls.key
kubectl create secret docker-registry regcred --docker-server=reg.example.com \
  --docker-username=bob --docker-password=pw
```

Read them back:

```bash
kubectl describe configmap app-config
kubectl get secret db-creds -o jsonpath='{.data.password}' | base64 -d
```

In Secret YAML, `data:` holds base64 values and `stringData:` holds plain text that the API server encodes for you. When you encode by hand use `echo -n 's3cr3t' | base64`; without `-n` a newline becomes part of the password.

## Use them in a Pod

This one manifest shows all four ways:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: app
spec:
  containers:
  - name: app
    image: nginx:1.27
    envFrom:                       # 1. every key becomes a variable
    - configMapRef:
        name: app-config
    env:
    - name: DB_PASSWORD            # 2. one key, under a name you choose
      valueFrom:
        secretKeyRef:
          name: db-creds
          key: password
    volumeMounts:
    - name: conf                   # 3. ConfigMap keys as files
      mountPath: /etc/app
    - name: creds                  # 4. Secret keys as files
      mountPath: /etc/db
      readOnly: true
  volumes:
  - name: conf
    configMap:
      name: app-config
  - name: creds
    secret:
      secretName: db-creds         # note: secretName, but configMap uses name
      defaultMode: 0400
```

The mirror-image fields are `secretRef` under `envFrom` and `configMapKeyRef` under `env`. In a volume each key becomes one file whose content is the value (decoded, for a Secret). Use `items` to pick keys and rename the files. Mounting a volume on a directory hides whatever the image had there; to add a single file to an existing directory, give the `volumeMount` a `subPath`.

Those two, and the pull Secret from above, in one Pod. The ConfigMap here was made with `kubectl create configmap proxy-conf --from-file=nginx.conf`, so its only key is `nginx.conf`:

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: proxy
spec:
  imagePullSecrets:                # Pod level: the docker-registry Secret, same namespace
  - name: regcred
  containers:
  - name: nginx
    image: nginx:1.27
    volumeMounts:
    - name: conf
      mountPath: /etc/nginx/conf.d/site.conf   # the full file path
      subPath: site.conf                       # one file from the volume; the rest of conf.d stays
  volumes:
  - name: conf
    configMap:
      name: proxy-conf
      items:                       # only this key, under the file name you choose
      - key: nginx.conf
        path: site.conf
```

Fastest route on the exam: `kubectl run app --image=nginx:1.27 --dry-run=client -o yaml > pod.yaml`, then add the blocks. For a Deployment, `kubectl set env deployment/web --from=configmap/app-config` adds all keys as variables without an editor.

## Updates and immutability

| How it is consumed | What happens when the ConfigMap or Secret changes |
|---|---|
| `env` / `envFrom` | Nothing. Variables are fixed when the container starts. Restart the Pods: `kubectl rollout restart deployment/web`. |
| Volume | Files are updated by the kubelet, usually within a minute. The application must re-read them. |
| Volume with `subPath` | Never updated. |

Setting `immutable: true` (a top-level field, next to `data`) makes the object read-only. It protects against accidents and reduces load on the API server. It cannot be switched off again: to change the data you delete and recreate the object, then restart the Pods.

## When it goes wrong

| Symptom | Cause | Fix |
|---|---|---|
| Pod status `CreateContainerConfigError` | The ConfigMap, the Secret, or a key named in `env` does not exist | `kubectl describe pod`: the event names the missing object or key. Create it or correct the reference. |
| Pod stuck in `ContainerCreating`, event `MountVolume.SetUp failed` | The ConfigMap or Secret of a **volume** does not exist | Create it; the kubelet retries by itself. |
| Variable has the old value | Consumed as env, Pods not restarted | `kubectl rollout restart` |
| Password is rejected by the app | Trailing newline from `echo` without `-n` | Recreate with `--from-literal` |

A reference can be marked `optional: true`, in which case a missing object or key is ignored instead of blocking the Pod.

## Exam traps

- `envFrom` names each variable exactly like its key. If the task asks for a different variable name, use `env` with `valueFrom` instead.
- ConfigMap and Secret must exist in the **same namespace** as the Pod. Remember `-n` on every command.
- `kubectl create secret` needs a type word: `generic`, `tls` or `docker-registry`.
- `kubectl edit secret` shows base64. To change a value, it is quicker to recreate: `kubectl create secret generic db-creds --from-literal=... --dry-run=client -o yaml | kubectl apply -f -`.
- `data` values in YAML must be base64; plain text there gives a decoding error. Use `stringData` for plain text.

## Find it in the docs

- [ConfigMaps](https://kubernetes.io/docs/concepts/configuration/configmap/)
- [Secrets](https://kubernetes.io/docs/concepts/configuration/secret/)
- [Configure a Pod to use a ConfigMap](https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/)
- [Distribute credentials securely using Secrets](https://kubernetes.io/docs/tasks/inject-data-application/distribute-credentials-secure/)

## Try it

```bash
kubectl create namespace try-config
kubectl -n try-config create configmap demo --from-literal=COLOR=blue
kubectl -n try-config create secret generic demo --from-literal=password=abc123
kubectl -n try-config get secret demo -o yaml               # base64, not encrypted
kubectl -n try-config get secret demo -o jsonpath='{.data.password}' | base64 -d; echo
kubectl -n try-config create deployment web --image=nginx:1.27
kubectl -n try-config set env deployment/web --from=configmap/demo
kubectl -n try-config rollout status deployment/web
kubectl -n try-config exec deploy/web -- printenv COLOR
kubectl delete namespace try-config
```

Then do the tasks for this topic.
