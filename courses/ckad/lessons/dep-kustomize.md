---
id: dep-kustomize
title: Adapt manifests with Kustomize
domain: deployment
competency: dep-kustomize
order: 4
minutes: 20
---

## The idea

You have working manifests and need them slightly different: in another namespace, with another image tag, with more replicas. Copying and editing the files gives you two copies to maintain. **Kustomize** leaves the files alone and describes the changes in one extra file, `kustomization.yaml`. A directory that contains that file is a **kustomization**.

Kustomize is built into kubectl, so there is nothing to install. It has no templates and keeps no record in the cluster: it reads YAML, changes it in memory and prints YAML.

```bash
kubectl kustomize <dir>      # render and print, change nothing
kubectl apply -k <dir>       # render and apply
kubectl diff -k <dir>        # what apply would change in the cluster
kubectl get -k <dir>         # the objects of this kustomization (also describe)
kubectl delete -k <dir>      # delete what the directory renders
```

## The kustomization file

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:                 # manifest files, or directories with their own kustomization.yaml
- deployment.yaml
- service.yaml
namespace: shop            # put every object in this namespace
namePrefix: prod-          # prod-web instead of web (nameSuffix adds at the end)
labels:                    # add labels to the metadata of every object
- pairs:
    env: prod
images:                    # change the image wherever the name nginx is used
- name: nginx
  newTag: "1.28"
replicas:                  # set replicas of a workload, by its original name
- name: web
  count: 3
```

Things to know about these fields:

- `namePrefix` also fixes references. If the Deployment mounts ConfigMap `web-config`, the reference becomes `prod-web-config`.
- `labels` touches only `metadata.labels`. Add `includeSelectors: true` to the entry to put the label into selectors and Pod templates as well.
- `images` matches on the image name without the tag. `newName` replaces the name, `newTag` the tag. Quote the tag.
- `replicas` and patches use the name from the original file (`web`), not the prefixed one.
- `commonAnnotations` is a map of annotations to add to every object, for example `commonAnnotations: {owner: team-a}`.
- `commonLabels` and `patchesStrategicMerge` from older material are deprecated. Use `labels` and `patches`. In an existing file you may also meet `bases` (now listed under `resources`) and `patchesJson6902` (now `patches` with a `target`).

## Generators and the name hash

`configMapGenerator` and `secretGenerator` build a ConfigMap or Secret from literals or files:

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- deployment.yaml
configMapGenerator:
- name: app-config
  literals:                # one key per KEY=value
  - LOG_LEVEL=info
  envs:                    # one key per line of the file
  - settings.env
  files:                   # one key per file: file name = key, content = value
  - nginx.conf
secretGenerator:
- name: app-secret
  literals:
  - API_KEY=s3cr3t
```

The generated object is not called `app-config` but `app-config-8mbdf7882g`: Kustomize appends a hash of the content. In your manifests and patches you write the plain name `app-config`, and Kustomize rewrites every reference to the hashed name. When the content changes, the name changes, so the Pod template changes and the Deployment rolls out new Pods. That solves the usual problem that Pods do not notice a changed ConfigMap.

To get a fixed name instead, add this to the kustomization:

```yaml
generatorOptions:
  disableNameSuffixHash: true
```

## Patches

For anything the fields above cannot do, use `patches`. A **strategic merge patch** is a piece of the object that contains only what should change. Kustomize finds the target by `kind` and `metadata.name`; containers are matched by `name`.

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

Save that as `cpu-patch.yaml` and list it. A **JSON 6902 patch** is a list of operations on paths instead, and needs a `target`. Both kinds can be a file (`path`) or inline (`patch`):

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- deployment.yaml
patches:
- path: cpu-patch.yaml             # strategic merge patch in a file
- target:                          # JSON 6902 patch, inline
    group: apps
    version: v1
    kind: Deployment
    name: web
  patch: |-
    - op: replace
      path: /spec/replicas
      value: 3
```

## Bases and overlays

The usual layout is one **base** with the common manifests and one **overlay** per environment. An overlay is a kustomization whose `resources` points at the base directory:

```text
app/
  base/             deployment.yaml  service.yaml  kustomization.yaml
  overlays/dev/     kustomization.yaml
  overlays/prod/    kustomization.yaml   patch files
```

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- ../../base
namespace: shop
namePrefix: prod-
replicas:
- name: web
  count: 3
```

The base knows nothing about its overlays, so you apply the overlay directory, never the base: `kubectl apply -k app/overlays/prod`. Manifests, patches and generator input files must lie in the kustomization's own directory or below it. Only another kustomization directory, such as the base, may be referenced outside it.

## Exam traps

| Symptom | Cause | Fix |
|---|---|---|
| `apply -f` on the directory fails or applies the plain files | `-f` does not run Kustomize | `kubectl apply -k <dir>` |
| Objects land in `default` or have no prefix | The base was applied | Apply the overlay directory |
| `replicas` or a patch changes nothing, or the build fails | It names `prod-web` | Use the original name `web` |
| `newTag: 1.30` is rejected or misread | YAML reads it as a number | `newTag: "1.30"` |
| Old `app-config-<hash>` ConfigMaps pile up | `apply -k` does not remove earlier generated objects | Delete them by hand |

Two more: do not edit the base when the task asks for an overlay, and do not type a hashed name into a manifest. Always run `kubectl kustomize <dir>` and read the output before you apply.

## Find it in the docs

- [Declarative management of Kubernetes objects using Kustomize](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/kustomization/)
- [kubectl kustomize](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_kustomize/)
- [kubectl apply](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_apply/)

## Try it

```bash
kubectl create namespace try-kustomize
mkdir -p /tmp/try-kustomize && cd /tmp/try-kustomize
kubectl create deployment web --image=nginx:1.27 --dry-run=client -o yaml > deployment.yaml

cat > kustomization.yaml <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- deployment.yaml
namespace: try-kustomize
namePrefix: demo-
images:
- name: nginx
  newTag: "1.28"
replicas:
- name: web
  count: 2
configMapGenerator:
- name: web-settings
  literals:
  - MODE=demo
EOF

kubectl kustomize .                       # read it: name, namespace, image, replicas, hashed ConfigMap
kubectl apply -k .
kubectl -n try-kustomize get deploy,cm
kubectl delete -k .
kubectl delete namespace try-kustomize
rm -rf /tmp/try-kustomize
```

Then do the tasks for this topic.
