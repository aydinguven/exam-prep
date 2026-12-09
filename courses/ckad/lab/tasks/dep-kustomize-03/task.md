---
id: dep-kustomize-03
title: An overlay with a generated ConfigMap and a patch
domain: deployment
competency: dep-kustomize
host: cp1
minutes: 14
difficulty: 3
kind: build
snapshot: false
docs:
  - label: Declarative management of Kubernetes objects using Kustomize
    url: https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/
  - label: Generating resources (configMapGenerator)
    url: https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/#generating-resources
  - label: Bases and overlays
    url: https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/#bases-and-overlays
---

## Task

The directory `/opt/ckad/dep-kustomize-03/base` on `cp1` is a Kustomize base for the `reports` application: a Deployment `reports` (container `app`) and a Service `reports`. The staging settings are in the file `/opt/ckad/dep-kustomize-03/overlays/staging/settings.env`, one `KEY=value` per line.

Create an overlay in `/opt/ckad/dep-kustomize-03/overlays/staging/kustomization.yaml` that uses the base and adds the following:

- every object goes into namespace `dep-kustomize-03`
- a ConfigMap named `report-settings` is generated from `settings.env`, with each line of the file as its own key. Keep the name suffix that Kustomize adds to generated objects
- the container `app` of Deployment `reports` loads all keys of that ConfigMap as environment variables with `envFrom`
- the container `app` requests cpu `100m` and memory `64Mi`

Then apply the overlay to the cluster. Do not change any file in `base`, and do not create the ConfigMap by hand.

## Hints

### Hint

The overlay's `resources` list points at the base by relative path, `../../base`. A `configMapGenerator` entry has a `name` and one of `literals`, `files` or `envs`. With `files` the whole file becomes one key; with `envs` every line becomes a key.

### Hint

The changes to the Deployment go into a patch listed under `patches`. A strategic merge patch is a partial Deployment: `apiVersion`, `kind`, `metadata.name`, and under `spec.template.spec.containers` the container with the same `name` and only the fields to add.

### Hint

In the patch, refer to the ConfigMap by its plain name `report-settings`. Kustomize appends a hash to the generated ConfigMap and rewrites the reference for you. `kubectl kustomize overlays/staging` shows both names; they must be equal.

## Checks

- The staging overlay renders one ConfigMap named report-settings-<hash>, and base/deployment.yaml is unchanged
- Container app of Deployment reports loads exactly the ConfigMap that the overlay renders, with envFrom
- That ConfigMap exists in namespace dep-kustomize-03 with the keys REPORT_FORMAT=pdf and CACHE_TTL=120
- Container app requests cpu 100m and memory 64Mi
- Deployment reports is rolled out and its Pod has REPORT_FORMAT=pdf in the environment

## Solution

```bash
cd /opt/ckad/dep-kustomize-03/overlays/staging
cat settings.env ../../base/deployment.yaml
vim app-patch.yaml
```

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: reports
spec:
  template:
    spec:
      containers:
      - name: app
        envFrom:
        - configMapRef:
            name: report-settings
        resources:
          requests:
            cpu: 100m
            memory: 64Mi
```

```bash
vim kustomization.yaml
```

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- ../../base
namespace: dep-kustomize-03
configMapGenerator:
- name: report-settings
  envs:
  - settings.env
patches:
- path: app-patch.yaml
```

```bash
kubectl kustomize .          # ConfigMap report-settings-<hash>, and the same name under envFrom
kubectl apply -k .
k -n dep-kustomize-03 get cm,deploy
k -n dep-kustomize-03 rollout status deployment/reports
k -n dep-kustomize-03 exec deploy/reports -- printenv REPORT_FORMAT CACHE_TTL
```

Why it works: the overlay takes the base as a resource and layers three things on it. `configMapGenerator` with `envs` turns each line of `settings.env` into one key, and names the ConfigMap `report-settings-` plus a hash of its content. The strategic merge patch is matched to the Deployment by kind and name, and to the container by its `name`, so only `envFrom` and `resources` are added to what the base defines. The patch uses the plain name `report-settings`; Kustomize knows which fields refer to ConfigMaps and rewrites the reference to the hashed name. When a setting changes later, the hash changes, the Pod template changes with it, and the Deployment rolls out new Pods that see the new values. `apply -k` does not remove the ConfigMap with the old hash: delete it yourself when nothing uses it anymore.
