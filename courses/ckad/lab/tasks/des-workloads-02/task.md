---
id: des-workloads-02
title: A nightly export and one run right now
domain: design
competency: des-workloads
host: cp1
minutes: 9
difficulty: 2
kind: build
snapshot: false
docs:
  - label: CronJob
    url: https://kubernetes.io/docs/concepts/workloads/controllers/cron-jobs/
  - label: Running automated tasks with a CronJob
    url: https://kubernetes.io/docs/tasks/job/automated-tasks-with-cron-jobs/
  - label: kubectl create job
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/kubectl_create_job/
---

## Task

The finance team wants the ledger exported every night, and once right now to see that it works.

In namespace `des-workloads-02`:

1. Create a CronJob named `ledger-export` that runs image `busybox:1.36` with the command `sh -c "echo ledger exported"` every day at 02:30. Write the schedule as `30 2 * * *`.
2. Configure the CronJob so that:
   - a new run is skipped while the previous one is still running,
   - a run that could not start within `120` seconds of its scheduled time is not started at all,
   - the last `5` successful Jobs and the last `2` failed Jobs are kept.
3. Without waiting for 02:30, start one run now: create a Job named `ledger-export-manual` from the CronJob. It must complete.

## Hints

### Hint

`kubectl create cronjob <name> --image=<image> --schedule="<cron>" -- <command>` covers step 1. The schedule has five fields: minute, hour, day of month, month, day of week. The other settings have no flags: generate YAML with `--dry-run=client -o yaml` and edit it, or create the CronJob and use `kubectl edit`.

### Hint

`kubectl explain cronjob.spec` lists the four fields for step 2. They sit directly under the CronJob's `spec`, next to `schedule`, not inside `jobTemplate`. The policy that skips a run has three possible values: `Allow`, `Forbid` and `Replace`.

### Hint

`concurrencyPolicy: Forbid`, `startingDeadlineSeconds: 120`, `successfulJobsHistoryLimit: 5`, `failedJobsHistoryLimit: 2`. For step 3, `kubectl create job --help` shows a `--from` flag that takes `cronjob/<name>`.

## Checks

- CronJob ledger-export has the schedule 30 2 * * *
- CronJob ledger-export runs image busybox:1.36
- CronJob ledger-export has concurrencyPolicy Forbid and startingDeadlineSeconds 120
- CronJob ledger-export keeps 5 successful and 2 failed Jobs
- Job ledger-export-manual was started from CronJob ledger-export
- Job ledger-export-manual completed successfully
- The Pod of Job ledger-export-manual printed the line ledger exported

## Solution

```bash
k -n des-workloads-02 create cronjob ledger-export --image=busybox:1.36 --schedule="30 2 * * *" \
  --dry-run=client -o yaml -- sh -c "echo ledger exported" > cronjob.yaml
vim cronjob.yaml      # add the four lines under spec
k -n des-workloads-02 apply -f cronjob.yaml

k -n des-workloads-02 create job ledger-export-manual --from=cronjob/ledger-export
k -n des-workloads-02 get jobs,pods
k -n des-workloads-02 logs job/ledger-export-manual
```

The manifest after the edit:

```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: ledger-export
spec:
  schedule: "30 2 * * *"
  concurrencyPolicy: Forbid
  startingDeadlineSeconds: 120
  successfulJobsHistoryLimit: 5
  failedJobsHistoryLimit: 2
  jobTemplate:
    spec:
      template:
        spec:
          restartPolicy: OnFailure
          containers:
          - name: ledger-export
            image: busybox:1.36
            command: ["sh", "-c", "echo ledger exported"]
```

Why it works: a CronJob does not run anything itself. At each time that matches `schedule` it creates a Job from `jobTemplate`, and the Job creates the Pod. `concurrencyPolicy: Forbid` makes it skip a run when the Job of the previous run has not finished, `startingDeadlineSeconds` is how late a run may still be started, and the two history limits say how many finished Jobs (and so their Pods and logs) stay around. `kubectl create job --from=cronjob/ledger-export` copies the same `jobTemplate` into a Job immediately, which is the standard way to test a CronJob without changing its schedule.
