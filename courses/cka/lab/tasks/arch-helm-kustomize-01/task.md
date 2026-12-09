---
id: arch-helm-kustomize-01
title: Install a Helm chart with your own values
domain: architecture
competency: arch-helm-kustomize
host: cp1
minutes: 7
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

A Helm chart for a small web application is on `cp1` in the directory `/opt/cka/arch-helm-kustomize-01/webapp`.

Install it as a release named `web` into the existing namespace `arch-helm-kustomize-01`, with these settings that differ from the chart's defaults:

- `3` replicas
- image tag `1.28`
- Service type `NodePort`

Find out which values the chart offers for this. Do not edit any file inside the chart directory.

## Hints

### Hint

`helm show values <chart>` prints the chart's default values, which are also the list of things you can change. A chart can be a directory path: `helm show values /opt/cka/arch-helm-kustomize-01/webapp`.

### Hint

`helm install <release> <chart> -n <namespace>` installs. Override values with `--set key=value` (nested keys use dots, for example `image.tag`), or put them in a YAML file of your own and pass `-f myvalues.yaml`.

### Hint

Check the result with `helm -n arch-helm-kustomize-01 list`, `helm -n arch-helm-kustomize-01 get values web`, and `kubectl -n arch-helm-kustomize-01 get deploy,svc`.

## Checks

- Release web is deployed in namespace arch-helm-kustomize-01
- Deployment web-webapp has 3 ready replicas
- Deployment web-webapp runs image nginx:1.28
- Service web-webapp is of type NodePort
- The values were given at install time and the chart defaults are unchanged

## Solution

```bash
cd /opt/cka/arch-helm-kustomize-01
helm show values ./webapp
# replicaCount: 1
# image:
#   repository: nginx
#   tag: "1.27"
# service:
#   type: ClusterIP
#   port: 80

helm install web ./webapp -n arch-helm-kustomize-01 \
  --set replicaCount=3 --set image.tag=1.28 --set service.type=NodePort

helm -n arch-helm-kustomize-01 list
helm -n arch-helm-kustomize-01 get values web
k -n arch-helm-kustomize-01 get deploy,svc
```

The same with a values file:

```bash
cat > /tmp/web-values.yaml <<EOF
replicaCount: 3
image:
  tag: "1.28"
service:
  type: NodePort
EOF
helm install web ./webapp -n arch-helm-kustomize-01 -f /tmp/web-values.yaml
```

Why it works: a chart is a set of manifest templates plus a `values.yaml` with defaults. At install time Helm merges your values over the defaults, fills in the templates, and sends the result to the API server. It records the release (chart, values and manifests) as a Secret in the release's namespace, which is why `-n` matters for every later `helm` command. Whether the chart comes from a repository (`helm repo add`, then `repo/chart`), an OCI registry or a local directory makes no difference to how values work.
