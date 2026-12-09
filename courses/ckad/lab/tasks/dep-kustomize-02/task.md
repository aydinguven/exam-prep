---
id: dep-kustomize-02
title: Write a kustomization for existing manifests
domain: deployment
competency: dep-kustomize
host: cp1
minutes: 9
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Declarative management of Kubernetes objects using Kustomize
    url: https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/
  - label: Kustomize feature list
    url: https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/#kustomize-feature-list
---

## Task

The directory `/opt/ckad/dep-kustomize-02/` on `cp1` holds two plain manifests of the `ledger` application: `deployment.yaml` (a Deployment named `ledger`, 1 replica, image `nginx:1.27`) and `service.yaml` (a Service named `ledger`). They must be deployed for the staging environment without editing them.

Create the file `/opt/ckad/dep-kustomize-02/kustomization.yaml` so that it uses both manifests and changes them as follows:

- every object goes into namespace `dep-kustomize-02`
- every object name gets the prefix `stage-`
- every object gets the label `team: payments`
- the image `nginx` uses the tag `1.28`
- the Deployment has `2` replicas

Then apply the kustomization to the cluster. Do not change `deployment.yaml` or `service.yaml`.

## Hints

### Hint

A kustomization starts with a `resources` list that names the manifest files. Each of the five changes is one more top-level field. `kubectl kustomize /opt/ckad/dep-kustomize-02` prints the result without applying it, so you can add one field at a time and look.

### Hint

The fields are `namespace`, `namePrefix`, `labels` (a list of entries with `pairs`), `images` (entries with `name` and `newTag`) and `replicas` (entries with `name` and `count`). Quote the tag so that it stays a string.

### Hint

In `replicas` the name is the one in the manifest, `ledger`, not `stage-ledger`. Apply the directory with `kubectl apply -k`, not `-f`.

## Checks

- kustomization.yaml exists and renders Deployment and Service stage-ledger in namespace dep-kustomize-02 from the unchanged manifests
- Deployment stage-ledger in namespace dep-kustomize-02 has 2 replicas and both are ready
- Deployment stage-ledger runs image nginx:1.28
- Deployment stage-ledger and Service stage-ledger carry the label team=payments
- Service stage-ledger has 2 ready endpoints

## Solution

```bash
cd /opt/ckad/dep-kustomize-02
vim kustomization.yaml
```

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- deployment.yaml
- service.yaml
namespace: dep-kustomize-02
namePrefix: stage-
labels:
- pairs:
    team: payments
images:
- name: nginx
  newTag: "1.28"
replicas:
- name: ledger
  count: 2
```

```bash
kubectl kustomize .          # read it: names, namespace, labels, image, replicas
kubectl apply -k .
k -n dep-kustomize-02 get deploy,svc --show-labels
```

Why it works: Kustomize reads the two manifests and changes them in memory, so the files stay as they were and can be reused for another environment. `namespace` and `namePrefix` apply to every object. `labels` adds the label to the metadata of each object and leaves selectors alone, so the Service still finds the Pods through `app: ledger`. `images` rewrites the tag wherever the image name `nginx` is used, and `replicas` finds the Deployment by its original name. `kubectl apply -k` renders all of that and applies the result. A strategic merge patch under `patches` that sets `spec.replicas: 2` would be an equally valid way to do the last point.
