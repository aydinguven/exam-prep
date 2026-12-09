---
id: env-crd-01
title: Use a custom resource you have never seen
domain: environment
competency: env-crd
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Custom resources
    url: https://kubernetes.io/docs/concepts/extend-kubernetes/api-extension/custom-resources/
  - label: Extend the Kubernetes API with CustomResourceDefinitions
    url: https://kubernetes.io/docs/tasks/extend-kubernetes/custom-resources/custom-resource-definitions/
---

## Task

The platform team has installed a CustomResourceDefinition in the API group `envcrd01.example.com`. It adds one new kind that applications use to switch features on and off. There is no documentation for it.

1. Find the kind and read its schema. Then create a custom resource of that kind named `dark-mode` in namespace `env-crd-01` that says:
   - the key the application looks up is `ui.dark-mode`
   - the feature is switched on
   - `25` percent of the users get it
2. Write the short name of the kind (the abbreviation `kubectl get` accepts) to the file `/opt/ckad/env-crd-01/shortname.txt`: only the short name, on one line.

Do not change the CustomResourceDefinition.

## Hints

### Hint

`kubectl get crd | grep envcrd01` shows the definition. `kubectl api-resources --api-group=envcrd01.example.com` prints the resource name, its short name, the `apiVersion` to use and the kind, all on one line.

### Hint

`kubectl explain <kind>.spec` prints the fields of a custom kind just like those of a built-in one, with their types and descriptions. Required fields are marked `-required-`.

### Hint

There is no `kubectl create` subcommand for a custom kind. Write a manifest with `apiVersion: envcrd01.example.com/v1`, the kind you found, `metadata.name` and `metadata.namespace`, and a `spec` with the three fields. The switch is a boolean, the share is an integer: do not quote them.

## Checks

- A custom resource named dark-mode of the installed kind exists in namespace env-crd-01
- Its feature key is ui.dark-mode and the feature is switched on
- Its rollout share is 25
- /opt/ckad/env-crd-01/shortname.txt holds the short name of the kind

## Solution

```bash
k get crd | grep envcrd01                              # featureflags.envcrd01.example.com
k api-resources --api-group=envcrd01.example.com
# NAME           SHORTNAMES   APIVERSION                NAMESPACED   KIND
# featureflags   ff           envcrd01.example.com/v1   true         FeatureFlag

k explain featureflag.spec                             # flagKey and enabled are required, rolloutPercent is optional

echo ff > /opt/ckad/env-crd-01/shortname.txt

cat <<EOF | k apply -f -
apiVersion: envcrd01.example.com/v1
kind: FeatureFlag
metadata:
  name: dark-mode
  namespace: env-crd-01
spec:
  flagKey: ui.dark-mode
  enabled: true
  rolloutPercent: 25
EOF

k -n env-crd-01 get ff
```

Why it works: a CustomResourceDefinition makes the API server serve a new kind. From that moment the kind shows up in `kubectl api-resources`, `kubectl explain` prints its schema, and objects of it are created from a manifest whose `apiVersion` is the CRD's group plus a served version. The API server checks every object against the schema: leave out `flagKey` or write `enabled: "yes"` and the request is refused with a message that names the field. Nothing reacts to this object, because no controller watches it here. It is stored data until an operator or the application itself reads it.
