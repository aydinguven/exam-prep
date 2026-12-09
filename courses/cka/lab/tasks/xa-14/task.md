---
id: xa-14
title: Define a custom resource type and create an object of it
domain: architecture
competency: arch-crd
host: cp1
minutes: 9
difficulty: 3
kind: build
snapshot: false
docs:
  - label: Extend the Kubernetes API with CustomResourceDefinitions
    url: https://kubernetes.io/docs/tasks/extend-kubernetes/custom-resources/custom-resource-definitions/
  - label: Custom Resources
    url: https://kubernetes.io/docs/concepts/extend-kubernetes/api-extension/custom-resources/
---

## Task

A backup operator will be installed later. Prepare its API.

1. Create a CustomResourceDefinition with these properties:
   - group `xa-14.example.com`
   - kind `Backup`, plural `backups`, singular `backup`, short name `bkp`
   - scope `Namespaced`
   - one version, `v1`, served and used for storage
   - a schema in which `spec` is an object with the fields `schedule` (type `string`) and `retention` (type `integer`)
2. Create a `Backup` object named `nightly` in namespace `xa-14` with `spec.schedule` set to `0 2 * * *` and `spec.retention` set to `7`.

## Hints

### Hint

The docs page "Extend the Kubernetes API with CustomResourceDefinitions" starts with a complete CRD example (CronTab). Copy it and replace group, names and schema properties. There is no imperative command for CRDs.

### Hint

The name of a CRD is not free: it must be `<plural>.<group>`, here `backups.xa-14.example.com`. Each version needs `served`, `storage` and a `schema.openAPIV3Schema`.

### Hint

The custom object uses `apiVersion: <group>/<version>` and `kind: Backup`. Quote the schedule in YAML, because it contains `*`. Afterwards `kubectl -n xa-14 get bkp` must list it.

## Checks

- CRD backups.xa-14.example.com exists and is Established
- The CRD defines kind Backup, scope Namespaced and short name bkp
- Version v1 is served and is the storage version
- The schema types spec.schedule as string and spec.retention as integer
- Backup nightly in xa-14 has schedule 0 2 * * * and retention 7

## Solution

```bash
cat <<'EOF' | k apply -f -
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: backups.xa-14.example.com
spec:
  group: xa-14.example.com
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
              properties:
                schedule:
                  type: string
                retention:
                  type: integer
EOF

k get crd backups.xa-14.example.com

cat <<'EOF' | k apply -f -
apiVersion: xa-14.example.com/v1
kind: Backup
metadata:
  name: nightly
  namespace: xa-14
spec:
  schedule: "0 2 * * *"
  retention: 7
EOF

k -n xa-14 get bkp
k explain backup.spec
```

Why it works: a CustomResourceDefinition tells the API server to serve a new resource type. As soon as the CRD is `Established`, the API server offers the endpoint `/apis/xa-14.example.com/v1/namespaces/<ns>/backups`, stores objects of that kind in etcd and validates them against the OpenAPI schema, so `retention: seven` would be rejected. kubectl discovers the new type by itself, which is why `get bkp` and `explain` work at once. Nothing acts on a `Backup` object yet: that is the job of a controller (an operator), which would watch these objects and do the real work.
