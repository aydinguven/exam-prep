---
id: dep-helm-02
title: Recover a release from a bad upgrade
domain: deployment
competency: dep-helm
host: cp1
minutes: 10
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: helm rollback
    url: https://helm.sh/docs/helm/helm_rollback/
  - label: helm upgrade
    url: https://helm.sh/docs/helm/helm_upgrade/
  - label: helm history
    url: https://helm.sh/docs/helm/helm_history/
---

## Task

In namespace `dep-helm-02` the catalog service runs as a Helm release named `shop`, installed from the chart in `/opt/ckad/dep-helm-02/catalog`. A colleague upgraded the release a moment ago and the rollout is stuck: the new Pods never start.

1. Find the last revision of the release that worked and roll the release back to it with Helm.
2. Then upgrade the release, from the same chart, so that it runs image tag `1.28`. Every setting that the working revision had must stay exactly as it was.

When you finish, Deployment `shop-catalog` must be completely rolled out on the new image. Make all changes through Helm, not by editing the objects with `kubectl`, and do not change any file inside the chart directory.

## Hints

### Hint

Look before you change anything: `helm -n dep-helm-02 history shop` lists the revisions, and `helm -n dep-helm-02 get values shop --revision <n>` shows which values each one set. `kubectl -n dep-helm-02 get pods` shows why the newest revision is not healthy.

### Hint

`helm rollback <release> <revision> -n <namespace>` brings back the manifests and the values of that revision. It does not delete anything from the history: it is saved as a new revision.

### Hint

An upgrade that passes a `--set` starts again from the chart's defaults, so the replica count and the Service port of the working revision would be lost. `--reuse-values` keeps the values of the current revision and puts your new one on top. Compare `helm get values shop` before and after.

## Checks

- Release shop is deployed and its history has at least 4 revisions
- A revision after the failed upgrade has exactly the values of revision 1 again (the rollback)
- The current values of release shop are image.tag 1.28, replicaCount 3 and service.port 8080
- Deployment shop-catalog runs image nginx:1.28
- Deployment shop-catalog has 3 replicas, all updated and ready, and no old Pods are left

## Solution

```bash
NS=dep-helm-02
helm -n $NS history shop                        # 1 superseded, 2 deployed
k -n $NS get pods                               # one new Pod in ErrImagePull / ImagePullBackOff
helm -n $NS get values shop                     # image.tag: 1.82, a tag that does not exist
helm -n $NS get values shop --revision 1        # replicaCount: 3, service.port: 8080

helm -n $NS rollback shop 1
k -n $NS rollout status deployment/shop-catalog
helm -n $NS history shop                        # revision 3 is the rollback

helm -n $NS upgrade shop /opt/ckad/dep-helm-02/catalog --reuse-values --set image.tag=1.28
k -n $NS rollout status deployment/shop-catalog
helm -n $NS get values shop                     # image.tag 1.28, replicaCount 3, service.port 8080
helm -n $NS history shop                        # revision 4 deployed
```

Instead of `--reuse-values` you can repeat everything: `--set image.tag=1.28 --set replicaCount=3 --set service.port=8080`.

Why it works: Helm stores every revision of a release (chart, values and rendered manifests) as a Secret in the namespace. Revision 2 was `deployed` although its Pods could not pull their image, because Helm reports that the manifests were applied, not that the application runs. `helm rollback shop 1` applies the manifests of revision 1 again and saves that as revision 3, with the values of revision 1. The last step is where releases usually get damaged: an upgrade that is given any `--set` or `-f` builds its values from the chart defaults plus what you pass, so `--set image.tag=1.28` alone would bring the release back to 1 replica and Service port 80. `--reuse-values` starts from the current revision's values instead.
