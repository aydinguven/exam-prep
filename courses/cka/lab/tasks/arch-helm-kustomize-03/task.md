---
id: arch-helm-kustomize-03
title: Build a production overlay with Kustomize
domain: architecture
competency: arch-helm-kustomize
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Declarative management of Kubernetes objects using Kustomize
    url: https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/
---

## Task

The directory `/opt/cka/arch-helm-kustomize-03/base` on `cp1` holds a Kustomize base: a Deployment `web` (one replica, `nginx:1.27`) and a Service `web`.

Create a production overlay in `/opt/cka/arch-helm-kustomize-03/overlays/prod/kustomization.yaml` that uses the base and changes it as follows:

- all objects go into namespace `arch-helm-kustomize-03`
- all object names get the prefix `prod-`
- all objects get the label `env: prod`
- the image `nginx` uses tag `1.28`
- the Deployment has `3` replicas

Then apply the overlay to the cluster. Do not change any file in `base`.

## Hints

### Hint

An overlay is just another directory with a `kustomization.yaml` whose `resources:` list points at the base directory by relative path: `../../base`.

### Hint

Each requirement is one top-level field: `namespace`, `namePrefix`, `labels` (a list with `pairs`), `images` (with `name` and `newTag`), and `replicas` (with `name` and `count`) or a patch. `kubectl kustomize <dir>` prints the result without applying it, so you can check as you go.

### Hint

Apply a kustomization directory with `kubectl apply -k <dir>`, not `-f`.

## Checks

- The overlay builds and renders a Deployment named prod-web with image nginx:1.28
- Deployment prod-web in arch-helm-kustomize-03 has 3 ready replicas
- Deployment prod-web runs image nginx:1.28
- Deployment prod-web and Service prod-web carry the label env=prod
- Service prod-web has ready endpoints
- The files in base are unchanged

## Solution

```bash
mkdir -p /opt/cka/arch-helm-kustomize-03/overlays/prod
cd /opt/cka/arch-helm-kustomize-03/overlays/prod
vim kustomization.yaml
```

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- ../../base
namespace: arch-helm-kustomize-03
namePrefix: prod-
labels:
- pairs:
    env: prod
images:
- name: nginx
  newTag: "1.28"
replicas:
- name: web
  count: 3
```

```bash
kubectl kustomize .            # read the output: names, namespace, labels, image, replicas
kubectl apply -k .
kubectl -n arch-helm-kustomize-03 get deploy,svc --show-labels
```

Why it works: Kustomize reads the base manifests and applies the overlay's transformations in memory, then hands the result to `kubectl apply`. The base files never change, so the same base can serve a `dev` and a `prod` overlay. `namePrefix` renames the objects and also fixes references between them, `images` rewrites the tag wherever that image name is used, and `replicas` refers to the object by its name in the base (`web`, before the prefix). `labels` adds the label to object metadata only; with `includeSelectors: true` it would also be added to selectors. A strategic merge patch under `patches:` that sets `spec.replicas: 3` is an equally valid way to do the last point.
