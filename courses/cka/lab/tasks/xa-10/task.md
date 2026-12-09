---
id: xa-10
title: Install a local Helm chart with overrides
domain: architecture
competency: arch-helm-kustomize
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: helm install
    url: https://helm.sh/docs/helm/helm_install/
  - label: Using Helm
    url: https://helm.sh/docs/intro/using_helm/
---

## Task

A chart for a small web application is stored on `cp1` in the directory `/opt/cka/xa-10/webapp`.

Install it as a Helm release named `web` in namespace `xa-10` with these changes to the chart defaults:

- 3 replicas instead of 1
- image tag `1.28` instead of `1.27`

Do not edit any file of the chart. The release must end up in status `deployed`, and its Deployment (`web-webapp`) must have 3 ready replicas.

## Hints

### Hint

Look at what the chart lets you configure before installing: `helm show values /opt/cka/xa-10/webapp`. The key names you need are in that output.

### Hint

`helm install <release> <chart directory> -n <namespace>` installs from a local directory. Values are overridden with `--set key=value` (nested keys with a dot), or with `-f` and a values file of your own.

### Hint

`helm install web /opt/cka/xa-10/webapp -n xa-10 --set replicaCount=3 --set image.tag=1.28`. If you already installed it with wrong values, use `helm upgrade` with the same flags. Check with `helm -n xa-10 list` and `helm -n xa-10 get values web`.

## Checks

- Helm release web is deployed in namespace xa-10
- The release values override replicaCount with 3
- Deployment web-webapp has 3 ready replicas
- Deployment web-webapp runs image nginx:1.28

## Solution

```bash
helm show values /opt/cka/xa-10/webapp
helm template web /opt/cka/xa-10/webapp --set replicaCount=3 --set image.tag=1.28 | less   # optional preview

helm install web /opt/cka/xa-10/webapp -n xa-10 \
  --set replicaCount=3 --set image.tag=1.28

helm -n xa-10 list
helm -n xa-10 get values web
k -n xa-10 get deploy web-webapp -o wide
```

Why it works: a chart is a set of templates plus a `values.yaml` with defaults. At install time Helm merges your overrides over the defaults, renders the templates into ordinary manifests and applies them, then records the result as a release (stored as a Secret in the release namespace). `--set replicaCount=3` and `--set image.tag=1.28` replace two defaults without touching the chart, so the same chart can be reused elsewhere. Scaling the Deployment with kubectl instead would work until the next `helm upgrade`, which would put the chart's value back.
