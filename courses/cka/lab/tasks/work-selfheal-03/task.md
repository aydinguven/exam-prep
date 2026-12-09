---
id: work-selfheal-03
title: A CronJob and a manual run of it
domain: workloads
competency: work-selfheal
host: cp1
minutes: 10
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

Work in namespace `work-selfheal-03`.

1. Create a CronJob named `report` that runs every 15 minutes (`*/15 * * * *`) with image `busybox:1.36` and the command `sh -c "date; echo report done"`.
2. Every Job it starts must:
   - need `2` successful Pods to count as complete,
   - run up to `2` Pods at the same time,
   - give up after `3` failed retries,
   - never restart a failed container in place (a failed Pod is replaced by a new Pod).
3. The CronJob must keep only the last `2` successful Jobs.
4. Do not wait for the schedule: start a Job named `report-now` from the CronJob right away and let it finish.

## Hints

### Hint

`kubectl create cronjob report --image=busybox:1.36 --schedule="*/15 * * * *" --dry-run=client -o yaml -- sh -c "date; echo report done"` writes most of the YAML for you.

### Hint

A CronJob wraps a Job, which wraps a Pod. `successfulJobsHistoryLimit` belongs to the CronJob `spec`. `completions`, `parallelism` and `backoffLimit` belong to `spec.jobTemplate.spec`. `restartPolicy` belongs to the Pod: `spec.jobTemplate.spec.template.spec`.

### Hint

`kubectl create job <name> --from=cronjob/<cronjob>` copies the Job template of a CronJob into a new Job that starts immediately.

## Checks

- CronJob report has the schedule */15 * * * *
- CronJob report uses image busybox:1.36
- Job template has completions 2 and parallelism 2
- Job template has backoffLimit 3 and restartPolicy Never
- CronJob report keeps 2 successful Jobs
- Job report-now has finished with 2 successful Pods

## Solution

```bash
k -n work-selfheal-03 create cronjob report --image=busybox:1.36 --schedule="*/15 * * * *" \
  --dry-run=client -o yaml -- sh -c "date; echo report done" > cj.yaml
vim cj.yaml
```

```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: report
  namespace: work-selfheal-03
spec:
  schedule: "*/15 * * * *"
  successfulJobsHistoryLimit: 2
  jobTemplate:
    spec:
      completions: 2
      parallelism: 2
      backoffLimit: 3
      template:
        spec:
          restartPolicy: Never
          containers:
          - name: report
            image: busybox:1.36
            command: ["sh", "-c", "date; echo report done"]
```

```bash
k apply -f cj.yaml
k -n work-selfheal-03 create job report-now --from=cronjob/report
k -n work-selfheal-03 get jobs,pods
```

Why it works: a CronJob creates a Job object at each scheduled time, and the Job creates Pods until `completions` of them have succeeded, at most `parallelism` at once. `backoffLimit` is the number of retries before the Job is marked failed. With `restartPolicy: Never` a failed container is not restarted inside its Pod; the Job controller creates a new Pod, which keeps the logs of the failed one around. `kubectl create cronjob` writes `restartPolicy: OnFailure`, so that line has to be changed. `create job --from` is the standard way to test a CronJob without waiting.
