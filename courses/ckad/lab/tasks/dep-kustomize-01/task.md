---
id: dep-kustomize-01
title: Deploy the production overlay
domain: deployment
competency: dep-kustomize
host: cp1
minutes: 5
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Declarative management of Kubernetes objects using Kustomize
    url: https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/
  - label: Bases and overlays
    url: https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/#bases-and-overlays
---

## Task

The manifests of the `api` application are on `cp1` in `/opt/ckad/dep-kustomize-01/`, organised for Kustomize: a `base` directory and two overlays, `overlays/dev` and `overlays/prod`. Nothing has been deployed yet.

1. Render the `prod` overlay without applying it and save the resulting manifests to the file `/opt/ckad/dep-kustomize-01/prod.yaml`.
2. Deploy the `prod` overlay to the cluster.

Do not change any file in `base` or `overlays`, and do not deploy the base or the `dev` overlay.

## Hints

### Hint

Read `overlays/prod/kustomization.yaml` first. Its `resources` entry points at the base, and the other fields say what the overlay changes: namespace, name prefix, a label, the image tag and the number of replicas.

### Hint

`kubectl kustomize <directory>` prints the manifests a kustomization produces and changes nothing in the cluster. Redirect the output to the file.

### Hint

A kustomization directory is applied with `kubectl apply -k <directory>`, not with `-f`. The directory to give is the overlay, `overlays/prod`. The overlay sets the namespace itself, so no `-n` is needed.

## Checks

- /opt/ckad/dep-kustomize-01/prod.yaml holds the rendered prod overlay (a Deployment and a Service named prod-api)
- Deployment prod-api in namespace dep-kustomize-01 has 3 replicas and all are ready
- Deployment prod-api runs image nginx:1.28
- Deployment prod-api carries the label env=prod and reads ConfigMap prod-api-settings
- Service prod-api has 3 ready endpoints
- Only the prod variant is deployed in the namespace

## Solution

```bash
cd /opt/ckad/dep-kustomize-01
cat overlays/prod/kustomization.yaml

kubectl kustomize overlays/prod > prod.yaml
grep -E 'name:|namespace:|image:|replicas:' prod.yaml

kubectl apply -k overlays/prod
k -n dep-kustomize-01 get deploy,svc,cm --show-labels
```

Why it works: the overlay's `kustomization.yaml` lists the base under `resources` and then describes the differences. Kustomize reads the base manifests, puts every object into namespace `dep-kustomize-01`, adds the prefix `prod-` to every name, adds the label `env: prod`, replaces the tag of the `nginx` image with `1.28` and sets 3 replicas. It also follows references: the Deployment reads its environment from ConfigMap `api-settings`, and because that ConfigMap is renamed to `prod-api-settings` the reference in the Pod template is renamed with it. `kubectl kustomize` only prints this result; `kubectl apply -k` sends it to the cluster. Applying the `base` directory instead would create an unprefixed `api` with 1 replica of `nginx:1.27` in your current namespace, because the base knows nothing about the overlay.
