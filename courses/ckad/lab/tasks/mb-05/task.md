---
id: mb-05
title: Repair a manifest written for an old cluster
domain: observability
competency: obs-deprecations
host: cp1
minutes: 5
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Deprecated API migration guide
    url: https://kubernetes.io/docs/reference/using-api/deprecation-guide/
  - label: CronJob
    url: https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/
  - label: Specifying a disruption budget for your application
    url: https://kubernetes.io/docs/tasks/run-application/configure-pdb/
---

## Task

The manifest `/opt/ckad/mb-05/invoice-jobs.yaml` was written for an older cluster. Applying it to this cluster fails.

Fix the file so that it works on this cluster, without changing what its two objects do, and apply it to namespace `mb-05`. The corrected file must stay at the same path.

## Hints

### Hint

Try it: `kubectl -n mb-05 apply -f /opt/ckad/mb-05/invoice-jobs.yaml`. The error says `no matches for kind ... in version ...`. The kind exists, but not in the API version the file asks for.

### Hint

`kubectl api-resources | grep -Ei 'cronjob|poddisruption'` shows the group and version this cluster serves for each kind. `kubectl explain cronjob | head -n 3` shows the same.

### Hint

CronJob is `batch/v1` and PodDisruptionBudget is `policy/v1`. For these two kinds only the `apiVersion` line changes; the rest of each object is valid as it is.

## Checks

- The manifest uses no v1beta1 API version any more
- The manifest passes a server-side dry run and still defines CronJob invoice-export and PodDisruptionBudget invoice-api
- CronJob invoice-export exists in mb-05 with schedule 15 4 1 * * and image busybox:1.36
- PodDisruptionBudget invoice-api exists in mb-05 with minAvailable 1 for the Pods labelled app=invoice-api

## Solution

```bash
cd /opt/ckad/mb-05
k -n mb-05 apply -f invoice-jobs.yaml          # no matches for kind "CronJob" in version "batch/v1beta1" ...
k api-resources | grep -Ei 'cronjob|poddisruption'

sed -i 's#^apiVersion: batch/v1beta1#apiVersion: batch/v1#; s#^apiVersion: policy/v1beta1#apiVersion: policy/v1#' invoice-jobs.yaml
k -n mb-05 apply --dry-run=server -f invoice-jobs.yaml
k -n mb-05 apply -f invoice-jobs.yaml
k -n mb-05 get cronjob,pdb
```

Why it works: an API version is served only for a limited number of releases after its replacement becomes stable. `batch/v1beta1` CronJob and `policy/v1beta1` PodDisruptionBudget both stopped being served in v1.25; their `v1` versions have existed since v1.21. The API server therefore knows the kinds but refuses the old versions. The deprecation guide lists, per release, which versions were removed and whether fields changed. For these two kinds nothing but the `apiVersion` changes. `kubectl convert` is a separate plugin and is not installed, so the file is fixed by hand.
