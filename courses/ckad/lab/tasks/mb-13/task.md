---
id: mb-13
title: Roll back one Helm release and remove another
domain: deployment
competency: dep-helm
host: cp1
minutes: 7
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: helm rollback
    url: https://helm.sh/docs/helm/helm_rollback/
  - label: helm history
    url: https://helm.sh/docs/helm/helm_history/
  - label: helm uninstall
    url: https://helm.sh/docs/helm/helm_uninstall/
---

## Task

In namespace `mb-13`, the parcel tracker runs as two Helm releases, `north` and `south`, both installed from the chart in `/opt/ckad/mb-13/tracker`.

1. Release `north` was upgraded a moment ago and its new Pods do not start. Roll the release back with Helm to the last revision whose Pods were running.
2. The south region is closed. Uninstall release `south` completely, so that its objects and its release history are gone.

Do not edit any file of the chart, and do not change the objects of the releases with `kubectl`.

## Hints

### Hint

`helm -n mb-13 list` shows both releases. `helm -n mb-13 history north` lists the revisions of `north`, and `helm -n mb-13 get values north --revision <n>` shows what each of them set. `kubectl -n mb-13 get pods` shows which Pods do not start, and why.

### Hint

Helm marks a revision `deployed` as soon as its manifests are applied, whether the Pods start or not. Find the newest revision whose values were fine, not the first one.

### Hint

`helm -n mb-13 rollback north <revision>` applies that revision again and saves it as a new one. `helm -n mb-13 uninstall south` deletes the release's objects and its history; do not add `--keep-history`.

## Checks

- Release north is deployed with the values of revision 2 (image.tag 1.28, replicaCount 2, region north)
- Deployment north-tracker runs nginx:1.28 with 2 replicas, all updated and ready
- Release south is uninstalled and has no release history left
- No Deployment, Service or ConfigMap of release south is left

## Solution

```bash
NS=mb-13
helm -n $NS list                                  # north (revision 3), south (revision 1)
helm -n $NS history north                         # 1 superseded, 2 superseded, 3 deployed
k -n $NS get pods                                 # one north Pod in ErrImagePull / ImagePullBackOff
for r in 1 2 3; do echo "== $r"; helm -n $NS get values north --revision $r; done
# == 1  image.tag not set (chart default 1.27), region north, replicaCount 2
# == 2  image.tag 1.28, region north, replicaCount 2
# == 3  image.tag 12.8, a tag that does not exist

helm -n $NS rollback north 2
k -n $NS rollout status deployment/north-tracker
helm -n $NS history north                         # revision 4: Rollback to 2

helm -n $NS uninstall south
helm -n $NS list                                  # only north
k -n $NS get deploy,svc,cm -l app.kubernetes.io/instance=south
```

Why it works: Helm saves every revision of a release, with its chart, values and rendered manifests, as a Secret in the namespace. Revision 3 is `deployed` although its new Pod cannot pull image `nginx:12.8`, because Helm only reports that the manifests were applied. The rolling update keeps the old Pods running, so the application still answers, but the rollout never finishes. Revision 2 is the last one that ran; revision 1 also worked, but rolling back to it would also downgrade the image to 1.27. `helm rollback north 2` (or `helm rollback north`, which goes to the previous revision) applies the manifests and values of revision 2 again as revision 4, and the Deployment returns to its 1.28 ReplicaSet. `helm uninstall` deletes all objects of `south` and then its history Secrets; with `--keep-history` the history would stay and `helm history south` would still answer.
