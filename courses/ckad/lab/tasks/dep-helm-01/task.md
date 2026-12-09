---
id: dep-helm-01
title: Install a chart with your own values
domain: deployment
competency: dep-helm
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Using Helm
    url: https://helm.sh/docs/intro/using_helm/
  - label: helm install
    url: https://helm.sh/docs/helm/helm_install/
---

## Task

The team that builds the shop's web front end ships it as a Helm chart. A copy of the chart is on `cp1` in the directory `/opt/ckad/dep-helm-01/storefront`.

Install it into the existing namespace `dep-helm-01` as a release named `front`, with two settings that differ from the chart's defaults:

- `2` replicas
- image tag `1.28`

Find out how the chart names these two settings. Leave every other setting at its default and do not change any file inside the chart directory.

## Hints

### Hint

`helm show values <chart>` prints the chart's default values, which is also the list of settings you can change. A chart can be a directory path.

### Hint

`helm install <release> <chart> -n <namespace>` installs. Each `--set key=value` overrides one value, and a dot walks into a nested key, for example `image.tag`.

### Hint

Without `-n dep-helm-01` the release goes into your current namespace. Check the result with `helm -n dep-helm-01 list`, `helm -n dep-helm-01 get values front` and `kubectl -n dep-helm-01 get deploy,svc`.

## Checks

- Release front is deployed in namespace dep-helm-01
- The release carries the values replicaCount 2 and image.tag 1.28, and the chart's values.yaml still has its defaults
- Deployment front-storefront runs image nginx:1.28
- Deployment front-storefront has 2 replicas and both are ready
- Service front-storefront has 2 ready endpoints

## Solution

```bash
helm show values /opt/ckad/dep-helm-01/storefront
# replicaCount: 1
# image:
#   repository: nginx
#   tag: "1.27"
# service:
#   port: 80

helm install front /opt/ckad/dep-helm-01/storefront -n dep-helm-01 \
  --set replicaCount=2 --set image.tag=1.28

helm -n dep-helm-01 list
helm -n dep-helm-01 get values front
k -n dep-helm-01 get deploy,svc,pods
```

The same with a values file of your own, outside the chart directory:

```bash
cat > ~/front-values.yaml <<EOF
replicaCount: 2
image:
  tag: "1.28"
EOF
helm install front /opt/ckad/dep-helm-01/storefront -n dep-helm-01 -f ~/front-values.yaml
```

Why it works: a chart is a set of manifest templates plus a `values.yaml` with defaults. At install time Helm lays your values over the defaults, fills in the templates and sends the result to the API server. The objects get their names from the release name, here `front-storefront`. Helm then saves the release (chart, values and manifests) as a Secret in the release's namespace, which is why every later `helm` command needs the same `-n`. Editing the chart's `values.yaml` would also change the result, but it changes the package for everyone who installs it; overriding at install time keeps the chart as it was delivered.
