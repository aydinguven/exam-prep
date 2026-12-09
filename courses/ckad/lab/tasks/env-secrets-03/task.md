---
id: env-secrets-03
title: Read a Secret back and store a TLS pair
domain: environment
competency: env-secrets
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Managing Secrets using kubectl
    url: https://kubernetes.io/docs/tasks/configmap-secret/managing-secret-using-kubectl/
  - label: Secrets, TLS Secrets
    url: https://kubernetes.io/docs/concepts/configuration/secret/#tls-secrets
  - label: kubectl create secret tls
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/kubectl_create_secret_tls/
---

## Task

In namespace `env-secrets-03` there is a Secret named `billing-api`. On `cp1`, the directory `/opt/ckad/env-secrets-03/` holds a certificate, `storefront.crt`, and its private key, `storefront.key`.

1. Find the value of the key `client_secret` in the Secret `billing-api` and write it, decoded, to the file `/opt/ckad/env-secrets-03/client-secret.txt`. The file must contain only that value, on one line.
2. In the same namespace, create a Secret named `storefront-tls` of the type `kubernetes.io/tls` that holds the certificate and the private key from the two files.

Do not change the Secret `billing-api` or the two files.

## Hints

### Hint

`kubectl get secret billing-api -o yaml` shows the values under `data`, base64-encoded. `kubectl describe secret` shows only their sizes. `-o jsonpath='{.data.<key>}'` prints a single value.

### Hint

base64 is an encoding, not encryption: pipe the value into `base64 -d` to get the plain text, and redirect the output into the answer file.

### Hint

TLS Secrets have their own subcommand: `kubectl create secret tls <name> --cert=<file> --key=<file>`. It sets the type and stores the files under the keys `tls.crt` and `tls.key`.

## Checks

- /opt/ckad/env-secrets-03/client-secret.txt contains the decoded value of key client_secret
- Secret storefront-tls has the type kubernetes.io/tls
- The certificate under tls.crt is the one in /opt/ckad/env-secrets-03/storefront.crt
- The private key under tls.key is the one in /opt/ckad/env-secrets-03/storefront.key

## Solution

```bash
cd /opt/ckad/env-secrets-03
k -n env-secrets-03 get secret billing-api -o jsonpath='{.data.client_secret}' | base64 -d > client-secret.txt
cat client-secret.txt; echo

k -n env-secrets-03 create secret tls storefront-tls --cert=storefront.crt --key=storefront.key
k -n env-secrets-03 get secret storefront-tls            # TYPE kubernetes.io/tls, DATA 2
k -n env-secrets-03 get secret storefront-tls -o jsonpath='{.data.tls\.crt}' | base64 -d | diff - storefront.crt
```

Why it works: a Secret keeps its values base64-encoded under `data`, and anyone who may read the Secret can decode them with `base64 -d`. `kubectl create secret tls` checks that the certificate and the key belong together, sets the type `kubernetes.io/tls`, and stores the two files under the fixed key names `tls.crt` and `tls.key`, which is what an Ingress or any other consumer of a TLS Secret expects. A dot inside a key name has to be escaped in jsonpath (`tls\.crt`), otherwise it is read as a separator between two fields.
