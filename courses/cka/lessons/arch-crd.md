---
id: arch-crd
title: Understand CRDs, install and configure operators
domain: architecture
competency: arch-crd
order: 8
minutes: 22
---

## The idea

The Kubernetes API has a fixed set of built-in types: Pod, Deployment, Service and so on. A **CustomResourceDefinition (CRD)** adds a new type to the API of your cluster without changing Kubernetes. Once a CRD named `backups.example.com` exists, `kubectl get backups` works, and you can create objects of kind `Backup`. Those objects are **custom resources (CRs)**.

A CRD on its own only stores data. The API server validates and saves a `Backup`, and nothing else happens. To make it do something you need a **controller**: a program that watches those objects and acts on them. A controller packaged together with its CRDs to run one kind of software is called an **operator**. The Calico installation in the lab is an example: the `tigera-operator` Deployment watches an object of kind `Installation` and creates everything Calico needs from it.

So the three words fit together like this:

| Word | What it is | Analogy with built-ins |
|---|---|---|
| CRD | The definition of a new type | The Deployment type itself |
| Custom resource | One object of that type | One Deployment you created |
| Operator | The controller that acts on those objects | The Deployment controller in kube-controller-manager |

## Looking at CRDs and custom resources

```bash
kubectl get crd                                   # every custom type in the cluster
kubectl api-resources --api-group=gateway.networking.k8s.io   # names, short names, namespaced?, kind
kubectl get crd gateways.gateway.networking.k8s.io -o yaml | less
kubectl describe crd gateways.gateway.networking.k8s.io | less

kubectl explain gateway                           # the schema, like for any built-in
kubectl explain gateway.spec.listeners
kubectl explain gateway --recursive | less        # the whole field tree
```

Custom resources behave like any other object: `kubectl get`, `describe`, `edit`, `delete`, `-n`, `-A`, `-o yaml`, labels and RBAC all work. If two groups have a type with the same name, use the full form: `kubectl get gateways.gateway.networking.k8s.io`.

The facts you are usually asked for, and where they are in the CRD:

| Question | Field |
|---|---|
| Group, kind, plural, short names | `spec.group`, `spec.names` |
| Namespaced or cluster-wide | `spec.scope` |
| Which versions exist, which are served | `spec.versions[*].name`, `.served` |
| In which version objects are stored | the one version with `storage: true` |
| Allowed and required fields | `spec.versions[*].schema.openAPIV3Schema` |
| Extra columns in `kubectl get` | `spec.versions[*].additionalPrinterColumns` |

## Writing a CRD

There is no `kubectl create crd`. Copy the example from the docs and adapt it. A complete one:

```yaml
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: crontabs.stable.example.com      # must be <plural>.<group>
spec:
  group: stable.example.com
  scope: Namespaced                      # or Cluster
  names:
    plural: crontabs
    singular: crontab
    kind: CronTab
    shortNames:
    - ct
  versions:
  - name: v1
    served: true                         # the API server offers this version
    storage: true                        # exactly one version is the storage version
    schema:
      openAPIV3Schema:
        type: object
        properties:
          spec:
            type: object
            required:
            - cronSpec
            properties:
              cronSpec:
                type: string
              replicas:
                type: integer
                minimum: 1
                default: 1
              mode:
                type: string
                enum: ["fast", "safe"]   # only these values are accepted
    additionalPrinterColumns:            # extra columns in kubectl get
    - name: Schedule
      type: string
      jsonPath: .spec.cronSpec
    - name: Age
      type: date
      jsonPath: .metadata.creationTimestamp
```

And a custom resource of that type. Its `apiVersion` is `<group>/<version>`:

```yaml
apiVersion: stable.example.com/v1
kind: CronTab
metadata:
  name: nightly
  namespace: default
spec:
  cronSpec: "0 2 * * *"
  replicas: 2
```

```bash
kubectl apply -f crd.yaml
kubectl get crd crontabs.stable.example.com        # wait until it is listed
kubectl apply -f crontab.yaml
kubectl get ct
```

A part of the schema marked `x-kubernetes-preserve-unknown-fields: true` accepts any fields, which is how a CRD without a detailed schema is written. `maximum` and `pattern` (a regular expression) are further checks next to `minimum` and `enum`.

The schema is enforced. A missing required field or a value outside the limits is rejected with a clear message, and unknown fields are dropped or refused. Deleting a CRD deletes **all** objects of that type.

## Installing an operator

Operators are installed with the same tools as everything else. The pattern is always: CRDs first, then the controller, then a custom resource that tells the operator what to build.

```bash
# 1a. From manifests published by the project
kubectl apply -f https://example.com/operator/crds.yaml
kubectl apply -f https://example.com/operator/operator.yaml

# 1b. Or with Helm
helm repo add example https://charts.example.com
helm install my-operator example/operator -n operator-system --create-namespace

# 2. Then create the custom resource the operator acts on
kubectl apply -f my-database.yaml
```

Use `kubectl create -f` or `kubectl apply --server-side -f` for very large CRD files; plain `apply` can fail because the object does not fit in the last-applied annotation.

## Inspecting an operator

An operator is an ordinary workload, so you inspect it with ordinary commands:

```bash
kubectl get crd | grep tigera                                  # the types it brought
kubectl -n tigera-operator get deploy,pods,sa                  # the controller
kubectl -n tigera-operator logs deploy/tigera-operator --tail=20
kubectl get clusterrolebinding | grep tigera                   # what it is allowed to do
kubectl get installations.operator.tigera.io                   # the custom resources it manages
kubectl describe installation default | less                   # status and events written by the operator
```

When a custom resource "does nothing", go through this list:

| Check | Command |
|---|---|
| Is the operator running? | `kubectl -n <ns> get pods` |
| What does it say? | `kubectl -n <ns> logs deploy/<operator>` |
| Did it report on the object? | `kubectl describe <kind> <name>`, read `Status` and `Events` |
| May it do its work? | `kubectl auth can-i ... --as=system:serviceaccount:<ns>:<sa>` |

## Exam traps

- A CRD name that is not exactly `<plural>.<group>`. The API server refuses it.
- Creating the custom resource before the CRD is established: `no matches for kind`. Apply the CRD first.
- Wrong `apiVersion` in the custom resource. It is the group plus a served version, not `apiextensions.k8s.io/v1`.
- Putting `required` in the wrong place. It is a list beside `properties`, on the object that owns the fields.
- Forgetting `type: object` at each level of the schema.
- Deleting a CRD to "clean up" and losing every object of that type, including ones an operator depends on.

## Find it in the docs

- [Custom resources](https://kubernetes.io/docs/concepts/extend-kubernetes/api-extension/custom-resources/)
- [Extend the Kubernetes API with CustomResourceDefinitions](https://kubernetes.io/docs/tasks/extend-kubernetes/custom-resources/custom-resource-definitions/)
- [Operator pattern](https://kubernetes.io/docs/concepts/extend-kubernetes/operator/)

## Try it

The lab has CRDs from Calico, Traefik and the Gateway API:

```bash
kubectl get crd
kubectl api-resources --api-group=operator.tigera.io
kubectl get crd installations.operator.tigera.io -o jsonpath='{range .spec.versions[*]}{.name} served={.served} storage={.storage}{"\n"}{end}'
kubectl explain installation.spec | head -40
kubectl get installation default -o yaml | head -40
kubectl -n tigera-operator get deploy,sa
```

Then do the tasks for this topic.
