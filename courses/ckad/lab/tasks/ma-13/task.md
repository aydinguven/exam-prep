---
id: ma-13
title: Upgrade a Helm release with new values
domain: deployment
competency: dep-helm
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: helm upgrade
    url: https://helm.sh/docs/helm/helm_upgrade/
  - label: Using Helm
    url: https://helm.sh/docs/intro/using_helm/
---

## Task

In namespace `ma-13`, a Helm release named `newsletter` is running. It was installed from the chart in the directory `/opt/ckad/ma-13/newsletter` on `cp1`, with the value `service.port=8080` set at install time.

Upgrade the release from the same chart so that:

- `replicaCount` is `3`
- `image.tag` is `1.28`

The release keeps its name and namespace, and the value `service.port=8080` must stay in effect. Do not edit any file of the chart, and do not change the release's objects with `kubectl`.

When you finish, the release is in status `deployed` and its Deployment `newsletter-web` has 3 ready replicas of `nginx:1.28`.

## Hints

### Hint

Look first: `helm -n ma-13 list`, `helm -n ma-13 get values newsletter` (the values given by the user) and `helm show values /opt/ckad/ma-13/newsletter` (the chart defaults and the key names).

### Hint

`helm upgrade <release> <chart directory> -n <namespace> --set key=value` renders the chart again with new values. Think about what happens to a value that was set at install time and is not repeated now.

### Hint

Add `--reuse-values` to keep the values of the current revision and merge the new `--set` values over them, or repeat `--set service.port=8080` yourself. Verify with `helm -n ma-13 get values newsletter` and `helm -n ma-13 history newsletter`.

## Checks

- Release newsletter is deployed in namespace ma-13 at revision 2 or higher
- The release values set replicaCount 3 and image.tag 1.28, and the chart defaults are untouched
- The upgraded release still carries service.port 8080 and the Service listens on it
- Deployment newsletter-web has 3 ready replicas of nginx:1.28

## Solution

```bash
helm -n ma-13 list
helm -n ma-13 get values newsletter                 # service.port: 8080
helm show values /opt/ckad/ma-13/newsletter

helm -n ma-13 upgrade newsletter /opt/ckad/ma-13/newsletter \
  --reuse-values --set replicaCount=3 --set image.tag=1.28

helm -n ma-13 history newsletter                    # 1 superseded, 2 deployed
helm -n ma-13 get values newsletter
k -n ma-13 rollout status deployment/newsletter-web
k -n ma-13 get deploy,svc
```

Why it works: a release is a chart plus a set of values, stored per revision as a Secret in the release's namespace. `helm upgrade` renders the chart again, applies the difference to the cluster and records revision 2. `--reuse-values` starts from the values of the current revision and merges the `--set` flags over them, so `service.port=8080` survives. Without it, an upgrade that passes any `--set` or `-f` builds the values from the chart defaults plus only the new flags, and the Service would go back to the default port. Changing the Deployment with `kubectl` would work until the next upgrade, which would put the chart's values back.
