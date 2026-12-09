---
id: env-crd
title: Custom resources, CRDs and operators
domain: environment
competency: env-crd
order: 1
minutes: 20
---

## The idea

Kubernetes ships with a fixed set of kinds: Pod, Deployment, Service and so on. A **CustomResourceDefinition (CRD)** adds a new kind to the API server of one cluster, without changing Kubernetes itself. Once a CRD named `featureflags.example.com` exists, `kubectl get featureflags` works and you can create objects of kind `FeatureFlag` from a manifest, the same way you create a ConfigMap. Such an object is a **custom resource**.

The API server stores and validates custom resources. It does nothing else with them. To make them do something, a program has to watch them and act on them: a **controller**. A controller that is shipped together with its CRDs to run one piece of software (a database, a certificate issuer, a message broker) is called an **operator**. You write a short `Database` object, and the operator creates the StatefulSet, Service and Secret behind it.

As an application developer you use what is installed: find the kinds, read their schema, create objects. You may also have to write a small CRD from a description. Writing or running an operator is not part of the exam.

## Discover what the cluster has

```bash
kubectl get crd                                        # every CRD; the name is <plural>.<group>
kubectl api-resources --api-group=example.com          # NAME, SHORTNAMES, APIVERSION, NAMESPACED, KIND
kubectl api-resources | grep -i flag                   # search through all groups
kubectl explain featureflag                            # the schema, as for a built-in kind
kubectl explain featureflag.spec                       # fields and types; required ones say -required-
kubectl explain featureflag --recursive                # the whole field tree
```

`kubectl api-resources` answers four questions in one line: the name to use with `kubectl get`, the short name, the `apiVersion` to write in a manifest, and whether the objects live in a namespace.

The same facts are in the CRD object (`kubectl get crd <name> -o yaml`):

| Question | Field in the CRD |
|---|---|
| Group, kind, plural, short names | `spec.group`, `spec.names` |
| Namespaced or cluster-wide | `spec.scope` |
| Which versions exist | `spec.versions[*].name` with `served` and `storage` |
| Allowed and required fields | `spec.versions[*].schema.openAPIV3Schema` |
| Columns printed by `kubectl get` | `spec.versions[*].additionalPrinterColumns` |

## Create a custom resource

There is no imperative command for a custom kind, so you write a manifest. Its `apiVersion` is `<group>/<version>`:

```yaml
apiVersion: example.com/v1
kind: FeatureFlag
metadata:
  name: dark-mode
  namespace: shop
spec:
  flagKey: ui.dark-mode
  enabled: true
  rolloutPercent: 25
```

```bash
kubectl apply -f flag.yaml
kubectl -n shop get featureflags              # or the short name: kubectl -n shop get ff
kubectl -n shop describe ff dark-mode
kubectl -n shop get ff dark-mode -o yaml
```

Everything you know from built-in kinds works: `edit`, `delete`, labels, `-A`, `-o jsonpath`, RBAC rules. If two groups have a resource with the same name, use the full form: `kubectl get featureflags.example.com`.

## Write a CRD

There is no `kubectl create crd` either. Copy the example from the docs page listed below and adapt it. This is the CRD behind the object above:

```yaml
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: featureflags.example.com        # must be <plural>.<group>
spec:
  group: example.com
  scope: Namespaced                     # or Cluster
  names:
    plural: featureflags                # used in kubectl get and in the URL
    singular: featureflag
    kind: FeatureFlag                   # used in manifests
    shortNames:
    - ff
  versions:
  - name: v1
    served: true                        # the API server offers this version
    storage: true                       # exactly one version is the stored one
    schema:
      openAPIV3Schema:
        type: object
        properties:
          spec:
            type: object
            required:                   # a list next to properties
            - flagKey
            - enabled
            properties:
              flagKey:
                type: string
              enabled:
                type: boolean
              rolloutPercent:
                type: integer
                minimum: 0
                maximum: 100
    additionalPrinterColumns:           # extra columns for kubectl get
    - name: Enabled
      type: boolean
      jsonPath: .spec.enabled
    - name: Rollout
      type: integer
      jsonPath: .spec.rolloutPercent
```

```bash
kubectl apply -f crd.yaml
kubectl get crd featureflags.example.com      # listed once it is established
kubectl explain featureflag.spec
```

The schema is enforced on every create and update. A missing required field, a wrong type or a number outside the limits is refused with a message that names the field, and fields the schema does not know are not stored. Deleting a CRD deletes every object of that kind.

## Operators

An operator is an ordinary workload, usually a Deployment with its own ServiceAccount, plus the CRDs it understands. The lab's network plugin is installed that way:

```bash
kubectl get crd | grep tigera                          # the kinds the operator brought
kubectl api-resources --api-group=operator.tigera.io
kubectl -n tigera-operator get deployments,pods        # the controller itself
kubectl get installations.operator.tigera.io           # the custom resource it acts on
kubectl describe installation default | tail -n 20     # status written by the operator
```

The pattern is always the same: someone installs the CRDs and the controller (manifests or Helm), you create a custom resource that says what you want, and you read its `status` and events to see what the operator did. A custom resource whose controller is missing or not running is accepted and stored, and nothing happens. If your object "does nothing", look at the operator's Pods and logs.

## Exam traps

- A CRD whose name is not exactly `<plural>.<group>` is refused.
- `apiVersion` of the custom resource is the group plus a served version, for example `example.com/v1`. It is not `apiextensions.k8s.io/v1`; that one belongs to the CRD.
- `required` is a list beside `properties`, on the object that owns the fields. Each level of the schema needs its `type`.
- Applying the custom resource in the same breath as its CRD can fail with `no matches for kind`. Apply the CRD first.
- As soon as you define `additionalPrinterColumns`, the AGE column is only shown if you add it yourself (type `date`, `.metadata.creationTimestamp`).

## Find it in the docs

- [Custom resources](https://kubernetes.io/docs/concepts/extend-kubernetes/api-extension/custom-resources/)
- [Extend the Kubernetes API with CustomResourceDefinitions](https://kubernetes.io/docs/tasks/extend-kubernetes/custom-resources/custom-resource-definitions/) (the example to copy, schema, printer columns, short names)
- [Operator pattern](https://kubernetes.io/docs/concepts/extend-kubernetes/operator/)

## Try it

```bash
kubectl create namespace try-crd

cat <<EOF | kubectl apply -f -
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: notes.trycrd.example.com
spec:
  group: trycrd.example.com
  scope: Namespaced
  names:
    plural: notes
    singular: note
    kind: Note
    shortNames:
    - nt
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
            - text
            properties:
              text:
                type: string
EOF

kubectl api-resources --api-group=trycrd.example.com
kubectl explain note.spec

cat <<EOF | kubectl apply -f -
apiVersion: trycrd.example.com/v1
kind: Note
metadata:
  name: first
  namespace: try-crd
spec:
  text: hello
EOF

kubectl -n try-crd get nt
kubectl -n try-crd patch note first --type=merge -p '{"spec":{"text":null}}'   # refused: text is required

kubectl delete crd notes.trycrd.example.com     # also deletes the Note
kubectl delete namespace try-crd
```

Then do the tasks for this topic.
