---
id: arch-helm-kustomize
title: Use Helm and Kustomize to install cluster components
domain: architecture
competency: arch-helm-kustomize
order: 6
minutes: 27
---

## The idea

Real software for Kubernetes is rarely one manifest. An ingress controller is a Deployment, a Service, RBAC, ConfigMaps and CRDs, and every cluster needs slightly different settings. Two tools handle that, in different ways:

- **Helm** is a package manager. A **chart** is a package of manifest templates with default **values**. Installing a chart creates a **release**, which Helm tracks, so it can upgrade, roll back and uninstall it as one unit.
- **Kustomize** is built into kubectl. It takes plain YAML files and applies changes on top (a name prefix, a namespace, another image tag) without templates and without touching the originals.

The lab has Helm v4. Everything below is the same in Helm v3, except where noted.

## Helm: finding and installing

```bash
helm repo add traefik https://traefik.github.io/charts    # register a chart repository under a name
helm repo update                                           # refresh the local index
helm repo list
helm search repo traefik                                   # charts in your repositories
helm search repo traefik --versions                        # every chart version

helm show values traefik/traefik | less                    # the settings you can change
helm show chart traefik/traefik                            # name, chart version, app version
```

Install with `helm install <release> <chart>`. The chart can be `repo/chart`, a local directory, a `.tgz` file, or an `oci://` address.

```bash
helm install web traefik/traefik \
  --namespace web --create-namespace \
  --version 43.1.0 \
  --set service.type=NodePort \
  -f my-values.yaml
```

| Flag | Meaning |
|---|---|
| `-n`, `--namespace` | Where the release lives. Needed again for every later command. |
| `--create-namespace` | Create the namespace if it is missing. |
| `--version` | Chart version. Without it, the newest. |
| `--set a.b=value` | Override one value. Nested keys use dots, several are separated by commas. |
| `-f file.yaml` | Override values from a file. Can be repeated; the last one wins. |
| `--wait` | Wait until the resources are ready. |
| `--dry-run=client` | Show what would be installed without doing it. |

`helm template web ./chart -f my-values.yaml` renders the manifests to the screen and never contacts the cluster. Use it to see what a value really changes, or to produce a file that somebody applies later:

```bash
helm template web traefik/traefik --version 43.1.0 -n web --set service.type=NodePort > web.yaml
```

A chart can carry CustomResourceDefinitions. `helm install` installs them if they are not there yet, and `--skip-crds` leaves them out. `helm template` leaves them out unless you add `--include-crds`.

## Helm: managing releases

```bash
helm list -A                              # all releases in all namespaces
helm -n web status web
helm -n web get values web                # the values you supplied (add --all for the defaults too)
helm -n web get manifest web              # the manifests that were applied

helm -n web upgrade web traefik/traefik --set deployment.replicas=2 --reuse-values
helm -n web history web                   # revisions: 1 superseded, 2 deployed
helm -n web rollback web 1                # back to revision 1, recorded as revision 3
helm -n web uninstall web
```

Things to know about upgrades:

- `helm upgrade` needs the chart again, not just the release name.
- If you pass any `--set` or `-f`, values from the previous revision that you do not repeat go back to the chart defaults. `--reuse-values` keeps them.
- `helm upgrade --install` installs when the release does not exist yet.
- `helm rollback` without a revision goes back one revision. A rollback never deletes history; it adds a revision.
- In Helm v4, `--atomic` is called `--rollback-on-failure` (the old name still works with a warning).

Helm stores each revision as a Secret of type `helm.sh/release.v1` in the release's namespace. That is why a release is invisible when you forget `-n`.

## Kustomize

A directory with a file named `kustomization.yaml` is a kustomization. The file lists resources and the changes to apply:

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:                 # files, or directories that contain a kustomization.yaml
- deployment.yaml
- service.yaml
namespace: shop            # put everything in this namespace
namePrefix: prod-          # prod-web instead of web
labels:                    # add labels to every object
- pairs:
    env: prod
images:                    # change image name or tag wherever nginx is used
- name: nginx
  newTag: "1.28"
replicas:                  # set replicas of a workload, by its original name
- name: web
  count: 3
configMapGenerator:        # build a ConfigMap; its name gets a content hash suffix
- name: app-config
  literals:
  - LOG_LEVEL=info
patches:                   # anything else: a partial manifest merged on top
- path: resources-patch.yaml
- target:                  # or a list of JSON operations on one object
    kind: Deployment
    name: web
  patch: |-
    - op: replace
      path: /spec/replicas
      value: 3
```

`secretGenerator` works like `configMapGenerator` and makes a Secret. Both take `literals`, `files` and `envs` (files with `KEY=value` lines). `generatorOptions: {disableNameSuffixHash: true}` at the top level keeps the generated names without the hash.

A patch file is a piece of the object with only the fields to change. `resources-patch.yaml` could be:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  template:
    spec:
      containers:
      - name: nginx
        resources:
          requests:
            cpu: 100m
```

The usual layout is one **base** and one **overlay** per environment. The overlay's `resources` points at the base directory:

```text
app/
  base/                 deployment.yaml  service.yaml  kustomization.yaml
  overlays/dev/         kustomization.yaml   (resources: [../../base], namePrefix: dev-)
  overlays/prod/        kustomization.yaml   (resources: [../../base], namePrefix: prod-, replicas, images)
```

```bash
kubectl kustomize overlays/prod       # render and print, change nothing
kubectl apply -k overlays/prod        # render and apply
kubectl diff -k overlays/prod         # what would change in the cluster
kubectl get -k overlays/prod          # show the objects
kubectl delete -k overlays/prod
```

## Which one

| | Helm | Kustomize |
|---|---|---|
| Input | Templates with `{{ .Values.x }}` | Plain manifests |
| Customise with | Values (`--set`, `-f`) | `kustomization.yaml` fields and patches |
| Tracks what is installed | Yes: releases, history, rollback | No, it only produces YAML |
| Command | `helm` | `kubectl apply -k`, `kubectl kustomize` |

## Exam traps

- Forgetting `-n`. `helm list` shows nothing and you think the release is gone; `helm list -A` finds it.
- `--set image.tag=1.30` is read as the number 1.3. Use `--set-string image.tag=1.30` or a values file with quotes.
- Upgrading with one `--set` and silently resetting the others. Add `--reuse-values` or repeat them.
- `kubectl apply -f overlays/prod` instead of `-k`. With `-f` kubectl tries to apply `kustomization.yaml` as an object and fails.
- In `replicas` and `patches`, using the name with the prefix. They refer to the name in the base.
- Editing the base when the task asks for an overlay.

## Find it in the docs

- [Using Helm](https://helm.sh/docs/intro/using_helm/)
- [Helm commands](https://helm.sh/docs/helm/)
- [Declarative management of Kubernetes objects using Kustomize](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/)

## Try it

The lab's Traefik was installed with Helm, so there is a real release to read:

```bash
helm version --short
helm list -A                               # note the NAME and NAMESPACE of the Traefik release
helm -n traefik history traefik
helm -n traefik get values traefik
helm -n traefik get manifest traefik | grep -c '^kind:'
kubectl -n traefik get secrets -l owner=helm

mkdir -p /tmp/kz && cd /tmp/kz
kubectl create deployment web --image=nginx:1.27 --dry-run=client -o yaml > deployment.yaml
printf 'resources:\n- deployment.yaml\nnamePrefix: demo-\nimages:\n- name: nginx\n  newTag: "1.28"\n' > kustomization.yaml
kubectl kustomize .
```

Then do the tasks for this topic.
