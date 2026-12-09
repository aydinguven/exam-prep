---
id: obs-deprecations-01
title: A CronJob manifest from an old cluster
domain: observability
competency: obs-deprecations
host: cp1
minutes: 5
difficulty: 1
kind: troubleshoot
snapshot: false
docs:
  - label: Deprecated API Migration Guide
    url: https://kubernetes.io/docs/reference/using-api/deprecation-guide/
  - label: CronJob
    url: https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/
  - label: kubectl api-resources
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_api-resources/
---

## Task

A colleague hands you the manifest `/opt/ckad/obs-deprecations-01/cronjob.yaml` on `cp1`. It was written for a much older cluster, and `kubectl apply` refuses it on this one.

1. Find out why the cluster rejects the file and repair the file itself, in place.
2. Apply the repaired file in namespace `obs-deprecations-01`.

The CronJob must keep its name `report`, its schedule, its image and its `concurrencyPolicy`. Change only what the cluster requires.

## Hints

### Hint

Try it first: `kubectl -n obs-deprecations-01 apply -f /opt/ckad/obs-deprecations-01/cronjob.yaml`. Read the error to the end. It names a kind and a version.

### Hint

The kind still exists, only that version of it is gone. `kubectl api-resources | grep -i cronjob` shows the version this cluster serves in the APIVERSION column. `kubectl explain cronjob | head -n 4` prints the same as GROUP and VERSION.

### Hint

Change the first line of the file to `apiVersion: batch/v1`. Nothing else in a CronJob changed between the two versions, so the rest of the file can stay as it is. Then apply it with `-n obs-deprecations-01`.

## Checks

- File /opt/ckad/obs-deprecations-01/cronjob.yaml uses apiVersion batch/v1
- CronJob report exists in namespace obs-deprecations-01 and runs every 15 minutes
- CronJob report runs image busybox:1.36 with concurrencyPolicy Forbid

## Solution

```bash
cd /opt/ckad/obs-deprecations-01
k -n obs-deprecations-01 apply -f cronjob.yaml
# error: resource mapping not found ... no matches for kind "CronJob" in version "batch/v1beta1"

k api-resources | grep -i cronjob          # cronjobs   cj   batch/v1   true   CronJob
k explain cronjob | head -n 4              # GROUP: batch   KIND: CronJob   VERSION: v1

sed -i 's#^apiVersion: batch/v1beta1#apiVersion: batch/v1#' cronjob.yaml
k -n obs-deprecations-01 apply -f cronjob.yaml
k -n obs-deprecations-01 get cronjob report
```

Why it works: a manifest names the API group and version it was written for. `batch/v1beta1` was a beta version of CronJob; it stopped being served in Kubernetes v1.25, so the API server has no idea what to do with the file, although the kind CronJob is still there under `batch/v1`. The message "ensure CRDs are installed first" is a generic guess by `kubectl` and does not apply. For CronJob the stable version has the same fields as the beta one, so the first line is the whole repair. The file has no namespace of its own, so `-n` decides where the object lands.
