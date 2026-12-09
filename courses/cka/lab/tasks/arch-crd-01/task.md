---
id: arch-crd-01
title: Create a CustomResourceDefinition and a custom resource
domain: architecture
competency: arch-crd
host: cp1
minutes: 12
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Extend the Kubernetes API with CustomResourceDefinitions
    url: https://kubernetes.io/docs/tasks/extend-kubernetes/custom-resources/custom-resource-definitions/
  - label: Custom resources
    url: https://kubernetes.io/docs/concepts/extend-kubernetes/api-extension/custom-resources/
---

## Task

A backup tool will be installed later. Its API type has to exist first.

1. Create a CustomResourceDefinition with these properties:
   - group `arch-crd-01.example.com`
   - kind `Backup`, plural `backups`, singular `backup`, short name `bkp`
   - namespaced
   - one version, `v1`, served and used for storage
   - schema: `spec` is an object with two fields, `schedule` (string, required) and `retentionDays` (integer, minimum `1`, maximum `365`)
2. In namespace `arch-crd-01`, create a `Backup` named `nightly` with schedule `0 2 * * *` and `retentionDays` `14`.

## Hints

### Hint

There is no `kubectl create crd`. Search the docs for "CustomResourceDefinition", copy the CronTab example from "Extend the Kubernetes API with CustomResourceDefinitions", and rename things. The object's name must be `<plural>.<group>`.

### Hint

The schema lives under `spec.versions[0].schema.openAPIV3Schema`. `required` is a list next to `properties`, at the level of the object that owns the field. Number limits are `minimum` and `maximum` on the field.

### Hint

Once the CRD exists, `kubectl api-resources | grep backup` shows the new type and `kubectl explain backup.spec` shows your schema. The custom resource's `apiVersion` is `<group>/<version>`.

## Checks

- CRD backups.arch-crd-01.example.com exists and is Established
- The CRD defines kind Backup, namespaced, with short name bkp
- Version v1 is served and is the storage version
- Backup nightly exists in arch-crd-01 with schedule "0 2 * * *" and retentionDays 14
- The schema rejects a Backup with retentionDays 0
- The schema rejects a Backup without a schedule

## Solution

```bash
vim crd.yaml
```

```yaml
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: backups.arch-crd-01.example.com
spec:
  group: arch-crd-01.example.com
  scope: Namespaced
  names:
    plural: backups
    singular: backup
    kind: Backup
    shortNames:
    - bkp
  versions:
  - name: v1
    served: true
    storage: true
    schema:
      openAPIV3Schema:
        type: object
        properties:
          spec:
            type: object
            required:
            - schedule
            properties:
              schedule:
                type: string
              retentionDays:
                type: integer
                minimum: 1
                maximum: 365
```

```bash
kubectl apply -f crd.yaml
kubectl get crd backups.arch-crd-01.example.com
kubectl explain backup.spec

cat <<EOF | kubectl apply -f -
apiVersion: arch-crd-01.example.com/v1
kind: Backup
metadata:
  name: nightly
  namespace: arch-crd-01
spec:
  schedule: "0 2 * * *"
  retentionDays: 14
EOF

kubectl -n arch-crd-01 get bkp
```

Why it works: a CustomResourceDefinition tells the API server about a new resource type: its group, its names, whether it is namespaced, and a schema per version. From then on the API server stores and validates objects of that kind like any built-in one, and `kubectl get`, `describe`, `explain` and RBAC all work with it. Nothing acts on a `Backup` yet; that would be the job of a controller (an operator). The schema is enforced on every create and update, so a `retentionDays` of 0 or a missing `schedule` is refused by the API server before anything is stored. Quote the schedule in YAML, because a value starting with `*` or containing `: ` can be misread.
