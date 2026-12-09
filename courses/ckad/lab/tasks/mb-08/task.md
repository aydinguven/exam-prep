---
id: mb-08
title: A production overlay for a Kustomize base
domain: deployment
competency: dep-kustomize
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Declarative management of Kubernetes objects using Kustomize
    url: https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/
  - label: Bases and overlays
    url: https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/#bases-and-overlays
---

## Task

The directory `/opt/ckad/mb-08/base/` on `cp1` is a Kustomize base for the `parcel-api` application: a Deployment `parcel-api` (container `api`, image `nginx:1.27`, 1 replica) and a Service `parcel-api`.

Create the overlay file `/opt/ckad/mb-08/overlays/prod/kustomization.yaml`. It uses the base and changes it as follows:

- every object goes into namespace `mb-08`
- every object name gets the prefix `prod-`
- every object gets the label `env: prod`
- the Deployment runs `3` replicas
- the image `nginx` uses the tag `1.28`

Apply the overlay to the cluster. Do not change any file in `base`.

## Hints

### Hint

An overlay is a directory with its own `kustomization.yaml` whose `resources` list points at the base by relative path. From `overlays/prod` that is `../../base`. `kubectl kustomize <dir>` prints the result without applying it.

### Hint

Each change has its own top-level field: `namespace`, `namePrefix`, `labels`, `replicas` and `images`. Older examples use `bases`, `commonLabels` and `patchesStrategicMerge`, which are deprecated: list the base under `resources` and use `labels` and `patches` instead.

### Hint

`replicas` takes a list of `name` and `count`, where `name` is the Deployment's name in the base. `images` takes `name: nginx` and `newTag`. Write the tag as the string `"1.28"`, otherwise YAML reads it as a number. Apply with `kubectl apply -k /opt/ckad/mb-08/overlays/prod`.

## Checks

- The overlay overlays/prod/kustomization.yaml uses the unchanged base and renders prod-parcel-api into namespace mb-08
- Deployment prod-parcel-api in namespace mb-08 has 3 replicas and all are ready
- Deployment prod-parcel-api runs image nginx:1.28 in container api
- Deployment prod-parcel-api and Service prod-parcel-api carry the label env=prod
- Service prod-parcel-api has 3 endpoints

## Solution

```bash
mkdir -p /opt/ckad/mb-08/overlays/prod
cd /opt/ckad/mb-08/overlays/prod
vim kustomization.yaml
```

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- ../../base
namespace: mb-08
namePrefix: prod-
labels:
- pairs:
    env: prod
replicas:
- name: parcel-api
  count: 3
images:
- name: nginx
  newTag: "1.28"
```

```bash
kubectl kustomize .          # prod-parcel-api twice, namespace mb-08, env: prod, nginx:1.28, replicas: 3
kubectl apply -k .
k -n mb-08 get deploy,svc --show-labels
k -n mb-08 rollout status deployment/prod-parcel-api
```

Why it works: the overlay takes the whole base as one resource and changes it in memory, so the base stays usable for other environments. `namespace` and `namePrefix` apply to every object; the Service keeps finding the Pods because the prefix changes names, not the `app: parcel-api` selector. `labels` adds `env: prod` to the metadata of each object and, unlike the deprecated `commonLabels`, leaves selectors alone unless you ask for it with `includeSelectors: true`. `replicas` finds the Deployment by its name in the base, and `images` rewrites the tag wherever the image `nginx` is used. A patch under `patches` that sets `spec.replicas: 3` would be an equally valid way to change the replica count.
