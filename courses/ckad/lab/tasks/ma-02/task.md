---
id: ma-02
title: A CronJob with limits on runs and history
domain: design
competency: des-workloads
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: CronJob
    url: https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/
  - label: Jobs
    url: https://kubernetes.io/docs/concepts/workloads/controllers/job/
---

## Task

Create a CronJob named `stock-report` in namespace `ma-02`:

- schedule: every 15 minutes, written as `*/15 * * * *`
- one container, image `busybox:1.36`, command `sh -c "echo stock-report-ok"`
- a new run must not start while the previous run is still active (`concurrencyPolicy` `Forbid`)
- keep `5` successful and `2` failed finished Jobs
- every Job the CronJob creates must be stopped by Kubernetes once it has been active for `30` seconds (`activeDeadlineSeconds` on the Job, not on the Pod)

## Hints

### Hint

`kubectl create cronjob <name> --image=<image> --schedule="<cron>" --dry-run=client -o yaml -- <command>` writes the skeleton. Save it to a file and add the missing fields.

### Hint

A CronJob has three levels: `spec` (CronJob), `spec.jobTemplate.spec` (Job) and `spec.jobTemplate.spec.template.spec` (Pod). `concurrencyPolicy`, `successfulJobsHistoryLimit` and `failedJobsHistoryLimit` belong to the first level.

### Hint

`activeDeadlineSeconds: 30` goes directly under `spec.jobTemplate.spec`. The Pod spec has a field with the same name, which is not what the task asks for. Test the result with `kubectl -n ma-02 create job t1 --from=cronjob/stock-report` and `kubectl -n ma-02 logs job/t1`.

## Checks

- CronJob stock-report is scheduled every 15 minutes
- The container of the CronJob uses image busybox:1.36
- concurrencyPolicy is Forbid
- The history limits are 5 successful and 2 failed Jobs
- The Job template sets activeDeadlineSeconds to 30
- A Job started from the CronJob completes and logs stock-report-ok

## Solution

```bash
k -n ma-02 create cronjob stock-report --image=busybox:1.36 --schedule="*/15 * * * *" \
  --dry-run=client -o yaml -- sh -c "echo stock-report-ok" > cj.yaml
vim cj.yaml
```

The file after editing:

```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: stock-report
  namespace: ma-02
spec:
  schedule: "*/15 * * * *"
  concurrencyPolicy: Forbid
  successfulJobsHistoryLimit: 5
  failedJobsHistoryLimit: 2
  jobTemplate:
    spec:
      activeDeadlineSeconds: 30
      template:
        spec:
          restartPolicy: OnFailure
          containers:
          - name: stock-report
            image: busybox:1.36
            command: ["sh", "-c", "echo stock-report-ok"]
```

```bash
k apply -f cj.yaml
k -n ma-02 create job t1 --from=cronjob/stock-report
k -n ma-02 logs job/t1
k -n ma-02 delete job t1
```

Why it works: a CronJob creates a Job from `jobTemplate` at every scheduled time, and the Job creates the Pod. Each level has its own settings. `concurrencyPolicy: Forbid` makes the CronJob controller skip a run while a Job of the previous run is still active. The two history limits say how many finished Jobs, and with them their Pods and logs, are kept. `activeDeadlineSeconds` in the Job spec is a time limit for the whole Job, retries included: when it is reached, the Job controller stops the Pods and marks the Job as failed.
