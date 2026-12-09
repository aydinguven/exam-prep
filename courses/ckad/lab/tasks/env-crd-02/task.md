---
id: env-crd-02
title: Write a CustomResourceDefinition from a description
domain: environment
competency: env-crd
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

Your team wants to describe message topics as Kubernetes objects. A controller for them comes later; the API type has to exist first.

1. Create a CustomResourceDefinition with these properties:
   - group `envcrd02.example.com`
   - kind `Topic`, plural `topics`, singular `topic`, short name `tp`
   - namespaced
   - exactly one version, `v1`, served and used for storage
   - schema: `spec` is an object with two fields, `owner` (a string, required) and `partitions` (an integer with a minimum of `1`)
   - one additional printer column named `Partitions`, of type `integer`, that shows `.spec.partitions`
2. In namespace `env-crd-02`, create a `Topic` named `orders-events` with owner `team-checkout` and `6` partitions.

## Hints

### Hint

There is no `kubectl create crd`. Open "Extend the Kubernetes API with CustomResourceDefinitions" in the docs, copy the first example and rename things. The name of the object must be `<plural>.<group>`.

### Hint

The schema goes under `spec.versions[0].schema.openAPIV3Schema`. Every level needs `type: object` and its own `properties`. `required` is a list that stands next to `properties` on the object that owns the field. A lower limit for a number is `minimum`.

### Hint

`additionalPrinterColumns` is a list beside `schema` in the version, with `name`, `type` and `jsonPath` per column. After `kubectl apply`, check with `kubectl get crd topics.envcrd02.example.com` and `kubectl explain topic.spec`, then write the Topic with `apiVersion: envcrd02.example.com/v1`.

## Checks

- CRD topics.envcrd02.example.com exists and is Established
- It defines kind Topic with plural topics and short name tp, namespaced
- Its only version is v1, served and used for storage
- The schema types spec.owner as string and spec.partitions as integer
- Printer column Partitions shows .spec.partitions as an integer
- Topic orders-events exists in env-crd-02 with owner team-checkout and partitions 6
- The API server accepts a valid Topic and rejects one without an owner
- The API server accepts a valid Topic and rejects one with partitions 0

## Solution

```bash
vim topic-crd.yaml
```

```yaml
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: topics.envcrd02.example.com
spec:
  group: envcrd02.example.com
  scope: Namespaced
  names:
    plural: topics
    singular: topic
    kind: Topic
    shortNames:
    - tp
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
            - owner
            properties:
              owner:
                type: string
              partitions:
                type: integer
                minimum: 1
    additionalPrinterColumns:
    - name: Partitions
      type: integer
      jsonPath: .spec.partitions
```

```bash
k apply -f topic-crd.yaml
k get crd topics.envcrd02.example.com
k explain topic.spec

cat <<EOF | k apply -f -
apiVersion: envcrd02.example.com/v1
kind: Topic
metadata:
  name: orders-events
  namespace: env-crd-02
spec:
  owner: team-checkout
  partitions: 6
EOF

k -n env-crd-02 get tp          # columns NAME and PARTITIONS
```

Why it works: the CRD tells the API server the group, the names, the scope and, per version, a schema. As soon as the CRD reports the condition `Established`, the API server serves the new resource and validates every Topic against the schema, so a Topic without `owner` or with `partitions: 0` is refused before anything is stored. The printer column only changes what `kubectl get` prints: the API server evaluates the JSON path for each object when it builds the table. No controller exists yet, so a Topic is stored data and nothing more.
