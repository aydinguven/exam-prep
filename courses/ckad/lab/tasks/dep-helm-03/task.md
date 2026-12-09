---
id: dep-helm-03
title: Find a release by its values and remove another
domain: deployment
competency: dep-helm
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: helm list
    url: https://helm.sh/docs/helm/helm_list/
  - label: helm get values
    url: https://helm.sh/docs/helm/helm_get_values/
  - label: helm uninstall
    url: https://helm.sh/docs/helm/helm_uninstall/
---

## Task

Namespace `dep-helm-03` holds several Helm releases that were all installed from the same chart, each with its own values. The chart is in `/opt/ckad/dep-helm-03/notifier` if you want to read it.

1. Exactly one of the releases was installed with the chart value `logLevel` set to `debug`. Write the name of that release to the file `/opt/ckad/dep-helm-03/debug-release.txt`: only the release name, on one line.
2. The push notifications are being retired. Uninstall the release named `push` completely, so that its objects and its release history are gone.

Do not change or remove any other release.

## Hints

### Hint

`helm list -n dep-helm-03` shows the releases of the namespace. Without `-n` you look at your current namespace and see nothing.

### Hint

`helm -n dep-helm-03 get values <release>` prints the values that were given to one release. The chart default for `logLevel` is `info`, so only a release that overrode it shows the key at all. A short loop over the release names saves typing.

### Hint

`helm -n dep-helm-03 uninstall <release>` deletes every object the release created and its history. Deleting the Deployment with `kubectl` is not the same: the release record would stay.

## Checks

- /opt/ckad/dep-helm-03/debug-release.txt names the release that sets logLevel to debug
- Release push is no longer in the release list of the namespace
- No Deployment, Service or ConfigMap of release push is left
- Releases mail and sms are the only ones left, both deployed and still at revision 1
- Deployments mail-notifier (2 ready) and sms-notifier (1 ready) are the only Deployments in the namespace

## Solution

```bash
NS=dep-helm-03
helm -n $NS list                                   # mail, push, sms
for r in $(helm -n $NS list -q); do echo "== $r"; helm -n $NS get values $r; done
# == mail   queue: mail, replicaCount: 2
# == push   queue: push, image.tag: 1.28
# == sms    queue: sms, logLevel: debug

echo sms > /opt/ckad/dep-helm-03/debug-release.txt

helm -n $NS uninstall push
helm -n $NS list                                   # mail and sms
k -n $NS get deploy,svc,cm
```

Why it works: every release keeps the values it was given, and `helm get values` shows exactly those, without the chart defaults (`--all` adds them). That makes it the quickest way to tell releases of the same chart apart. `helm uninstall` deletes all objects that belong to the release and then its history, which is stored as Secrets in the namespace, so nothing of `push` is left. The other releases are separate records with their own objects (`mail-notifier`, `sms-notifier`) and are not touched.
