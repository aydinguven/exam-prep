---
id: stor-sc-01
title: Create a StorageClass and make it the only default
domain: storage
competency: stor-sc
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Storage classes
    url: https://kubernetes.io/docs/concepts/storage/storage-classes/
  - label: Change the default StorageClass
    url: https://kubernetes.io/docs/tasks/administer-cluster/change-default-storage-class/
---

## Task

1. Create a StorageClass named `stor-sc-01-fast` with:
   - provisioner `rancher.io/local-path`
   - volumes are only created and bound once a Pod that uses the claim is scheduled
   - reclaim policy `Retain`
   - claims of this class may be expanded later
2. Make `stor-sc-01-fast` the default StorageClass of the cluster. It must be the only default.

Do not delete any existing StorageClass.

## Hints

### Hint

`kubectl get sc` shows every class with its provisioner, reclaim policy, binding mode and whether expansion is allowed. The default class has `(default)` after its name. Look at what is default right now.

### Hint

A StorageClass has no `spec`: `provisioner`, `reclaimPolicy`, `volumeBindingMode` and `allowVolumeExpansion` are top-level fields. "Only once a Pod is scheduled" is `volumeBindingMode: WaitForFirstConsumer`.

### Hint

The default is set with the annotation `storageclass.kubernetes.io/is-default-class: "true"`. Another class already has it, so set it to `"false"` there: `kubectl annotate sc <name> storageclass.kubernetes.io/is-default-class=false --overwrite`.

## Checks

- StorageClass stor-sc-01-fast uses the provisioner rancher.io/local-path
- It has volumeBindingMode WaitForFirstConsumer and reclaimPolicy Retain
- It allows volume expansion
- It is marked as the default class
- StorageClass stor-sc-01-legacy still exists and exactly one class is marked default

## Solution

```bash
k get sc                                   # stor-sc-01-legacy (default)
vim sc.yaml
```

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: stor-sc-01-fast
  annotations:
    storageclass.kubernetes.io/is-default-class: "true"
provisioner: rancher.io/local-path
reclaimPolicy: Retain
volumeBindingMode: WaitForFirstConsumer
allowVolumeExpansion: true
```

```bash
k apply -f sc.yaml
k annotate sc stor-sc-01-legacy storageclass.kubernetes.io/is-default-class=false --overwrite
k get sc
```

Why it works: a StorageClass is a template for creating volumes on demand: which provisioner makes them and with which settings. The default class is simply the one carrying the annotation `storageclass.kubernetes.io/is-default-class: "true"`; a claim without `storageClassName` gets that class filled in. If two classes are marked, Kubernetes picks the most recently created one, which is confusing, so the old mark is removed. `allowVolumeExpansion: true` only permits editing a claim to a larger size; whether the resize really happens depends on the provisioner.
