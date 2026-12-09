---
id: arch-crd-02
title: Inspect an installed operator and use its custom resource
domain: architecture
competency: arch-crd
host: cp1
minutes: 10
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Custom resources
    url: https://kubernetes.io/docs/concepts/extend-kubernetes/api-extension/custom-resources/
  - label: Operator pattern
    url: https://kubernetes.io/docs/concepts/extend-kubernetes/operator/
  - label: Extend the Kubernetes API with CustomResourceDefinitions
    url: https://kubernetes.io/docs/tasks/extend-kubernetes/custom-resources/custom-resource-definitions/
---

## Task

A "cache operator" has been installed in the cluster. It runs in namespace `arch-crd-02` and brings one custom resource type whose API group is `arch-crd-02.example.com`. There is no documentation.

1. Inspect the operator and its CustomResourceDefinition, and create the file `/opt/cka/arch-crd-02/crd-info.txt` with exactly these four lines, each in the form `key=value` with no spaces:
   - `kind=` the kind of the custom resource
   - `shortName=` its short name
   - `storageVersion=` the version in which objects are stored
   - `serviceAccount=` the ServiceAccount the operator's Pod runs as
2. Create a custom resource of that kind named `sessions` in namespace `arch-crd-02`, using the storage version. Set the engine to `redis` and the size to `256` Mi. Find the field names in the CRD's schema.

## Hints

### Hint

`kubectl get crd | grep arch-crd-02` finds the definition, and `kubectl api-resources --api-group=arch-crd-02.example.com` shows the kind, short name and whether it is namespaced.

### Hint

A CRD can have several versions; exactly one has `storage: true`. `kubectl get crd <name> -o yaml` shows them all. `kubectl explain <kind>.spec` prints the fields of the schema, with required ones marked.

### Hint

The operator is a normal Deployment. `kubectl -n arch-crd-02 get deploy,sa` and `kubectl -n arch-crd-02 get deploy <name> -o jsonpath='{.spec.template.spec.serviceAccountName}'`.

## Checks

- crd-info.txt has the kind of the custom resource
- crd-info.txt has the short name
- crd-info.txt has the storage version
- crd-info.txt has the operator's ServiceAccount
- Cache sessions exists in arch-crd-02 with engine redis and sizeMi 256

## Solution

```bash
kubectl get crd | grep arch-crd-02                       # caches.arch-crd-02.example.com
kubectl api-resources --api-group=arch-crd-02.example.com
# NAME     SHORTNAMES   APIVERSION                    NAMESPACED   KIND
# caches   cch          arch-crd-02.example.com/v1    true         Cache

kubectl get crd caches.arch-crd-02.example.com \
  -o jsonpath='{range .spec.versions[*]}{.name} served={.served} storage={.storage}{"\n"}{end}'
# v1alpha1 served=true storage=false
# v1 served=true storage=true

kubectl -n arch-crd-02 get deploy,sa
kubectl -n arch-crd-02 get deploy cache-operator -o jsonpath='{.spec.template.spec.serviceAccountName}{"\n"}'

cat > /opt/cka/arch-crd-02/crd-info.txt <<EOF
kind=Cache
shortName=cch
storageVersion=v1
serviceAccount=cache-operator
EOF

kubectl explain cache.spec            # engine <string> -required-, sizeMi <integer> -required-, replicas <integer>

cat <<EOF | kubectl apply -f -
apiVersion: arch-crd-02.example.com/v1
kind: Cache
metadata:
  name: sessions
  namespace: arch-crd-02
spec:
  engine: redis
  sizeMi: 256
EOF

kubectl -n arch-crd-02 get cch
```

Why it works: an operator is a controller, usually a Deployment with its own ServiceAccount and RBAC, plus one or more CRDs that define the objects it manages. Everything about the custom type is readable from the CRD: names under `spec.names`, versions under `spec.versions` (several can be served, one is stored), and the schema, which `kubectl explain` prints in readable form. A custom resource is then written like any other object, with `apiVersion: <group>/<version>`. The schema here also fills in a default (`replicas: 1`) and rejects engines other than `redis` and `memcached`.
