---
id: arch-helm-kustomize-02
title: Upgrade a Helm release, then roll it back
domain: architecture
competency: arch-helm-kustomize
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: helm upgrade
    url: https://helm.sh/docs/helm/helm_upgrade/
  - label: helm rollback
    url: https://helm.sh/docs/helm/helm_rollback/
  - label: Using Helm
    url: https://helm.sh/docs/intro/using_helm/
---

## Task

In namespace `arch-helm-kustomize-02` a Helm release named `api` is running. It was installed from the chart in `/opt/cka/arch-helm-kustomize-02/webapp` and is at revision 1: image `nginx:1.27`, 2 replicas.

1. Upgrade the release, using the same chart, so that it runs image tag `1.28` with `4` replicas.
2. The new version is rejected. Roll the release back to revision `1`.

When you finish, the release history must show the upgrade and the rollback, and the Deployment `api-webapp` must run `nginx:1.27` with 2 ready replicas again.

## Hints

### Hint

Look before you change: `helm -n arch-helm-kustomize-02 list`, `helm -n arch-helm-kustomize-02 get values api` and `helm -n arch-helm-kustomize-02 history api`.

### Hint

`helm upgrade <release> <chart> -n <namespace> --set ...` needs the chart again, here the directory path. The value names are in `helm show values <chart>`.

### Hint

`helm rollback <release> <revision> -n <namespace>`. A rollback does not delete history: it creates a new revision with the old content.

## Checks

- Release api is deployed and its history has at least 3 revisions
- An earlier revision of the release set image tag 1.28 and 4 replicas
- Deployment api-webapp runs image nginx:1.27
- Deployment api-webapp has 2 ready replicas

## Solution

```bash
NS=arch-helm-kustomize-02
helm -n $NS list
helm -n $NS get values api                 # replicaCount: 2

helm -n $NS upgrade api /opt/cka/arch-helm-kustomize-02/webapp \
  --set image.tag=1.28 --set replicaCount=4
helm -n $NS history api                    # 1 superseded, 2 deployed
k -n $NS get deploy api-webapp -o wide     # nginx:1.28, 4 replicas

helm -n $NS rollback api 1
helm -n $NS history api                    # 3 deployed: the rollback
k -n $NS get deploy api-webapp -o wide     # nginx:1.27, 2 replicas
```

Why it works: Helm stores every revision of a release (chart, values and rendered manifests) as a Secret in the namespace. `helm upgrade` renders the chart with the new values, applies the difference and saves it as revision 2. `helm rollback api 1` takes the manifests of revision 1 and applies them again as revision 3, so the image and the replica count both return to what revision 1 had. One thing to remember about upgrades: when you pass any `--set` or `-f`, values from the previous revision that you do not repeat fall back to the chart defaults, unless you add `--reuse-values`. That is why the solution sets both values explicitly.
