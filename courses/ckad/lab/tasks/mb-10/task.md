---
id: mb-10
title: Create an object of a custom kind
domain: environment
competency: env-crd
host: cp1
minutes: 5
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Extend the Kubernetes API with CustomResourceDefinitions
    url: https://kubernetes.io/docs/tasks/extend-kubernetes/custom-resources/custom-resource-definitions/
  - label: Custom Resources
    url: https://kubernetes.io/docs/concepts/extend-kubernetes/api-extension/custom-resources/
---

## Task

The CustomResourceDefinition `deliverywindows.mb10.example.com` is installed on the cluster. Its objects describe when a depot accepts deliveries.

In namespace `mb-10`, create an object of this kind named `hamburg-late` that says:

- the depot is `hamburg-3`
- the window opens at hour `18` and closes at hour `22` (whole numbers)
- the largest vehicle accepted is a `truck`
- express deliveries are accepted (a boolean)

Use the field names of the kind's schema. Do not change the CustomResourceDefinition.

## Hints

### Hint

`kubectl api-resources --api-group=mb10.example.com` prints the resource name, its short name, the `apiVersion` to use and the kind on one line.

### Hint

`kubectl explain <kind>.spec` lists the fields of a custom kind with their types and descriptions, just like for a built-in kind. Required fields are marked `-required-`, and a field that accepts only a fixed set of values lists them as well.

### Hint

There is no `kubectl create` subcommand for a custom kind: write a manifest with `apiVersion: mb10.example.com/v1`, `kind: DeliveryWindow`, the name, the namespace and a `spec`. Do not quote the hours or the boolean, or the API server rejects them as strings.

## Checks

- A DeliveryWindow named hamburg-late exists in namespace mb-10
- Its depot is hamburg-3 and its largest vehicle is truck
- It opens at hour 18, closes at hour 22 and accepts express deliveries

## Solution

```bash
k api-resources --api-group=mb10.example.com
# NAME              SHORTNAMES   APIVERSION            NAMESPACED   KIND
# deliverywindows   dwin         mb10.example.com/v1   true         DeliveryWindow
k explain deliverywindow.spec        # depot, opensAt, closesAt required; vehicle is an enum; express a boolean

cat <<EOF | k apply -f -
apiVersion: mb10.example.com/v1
kind: DeliveryWindow
metadata:
  name: hamburg-late
  namespace: mb-10
spec:
  depot: hamburg-3
  opensAt: 18
  closesAt: 22
  vehicle: truck
  express: true
EOF

k -n mb-10 get dwin
```

Why it works: a CustomResourceDefinition adds a new resource to the API server, and from then on its objects are created, listed and deleted with `kubectl` like any built-in kind. The `apiVersion` of an object is the CRD's group plus one of its served versions. The CRD's OpenAPI schema is what `kubectl explain` prints, and the API server validates every object against it: required fields must be present, `opensAt` and `closesAt` must be integers in their range, `vehicle` must be one of the listed values, and `express` must be a real boolean. A value of the wrong type is rejected when you apply the manifest, not later.
