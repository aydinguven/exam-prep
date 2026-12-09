---
id: des-workloads-01
title: Run a batch of work to completion
domain: design
competency: des-workloads
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Jobs
    url: https://kubernetes.io/docs/concepts/workloads/controllers/job/
  - label: kubectl create job
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/kubectl_create_job/
---

## Task

A batch of 6 invoices has to be processed once. Each Pod processes one invoice and then exits.

In namespace `des-workloads-01`, create a Job named `invoice-batch`:

- image `busybox:1.36`, running the command `sh -c "echo invoice processed"`
- `6` Pods must finish successfully
- at most `3` Pods run at the same time
- failed Pods are retried at most `2` times before the Job is marked as failed

Wait until the Job has completed.

## Hints

### Hint

`kubectl create job <name> --image=<image> -- <command>` creates a Job, but it has no flags for the three numbers. Add `--dry-run=client -o yaml` to get a manifest you can edit.

### Hint

`kubectl explain job.spec` lists the fields. The three you need sit directly under `spec`, next to `template`: one counts the successful Pods wanted, one limits how many run together, one limits the retries.

### Hint

Under `spec`: `completions: 6`, `parallelism: 3`, `backoffLimit: 2`. A Job's Pod template cannot be changed after creation, so if the Job already exists with the wrong command, delete it and apply again. `kubectl -n des-workloads-01 get job invoice-batch -w` shows the COMPLETIONS column climb to `6/6`.

## Checks

- Job invoice-batch uses image busybox:1.36
- Job invoice-batch has completions 6 and parallelism 3
- Job invoice-batch has backoffLimit 2
- Job invoice-batch finished with 6 successful Pods
- Each of the 6 Pods printed the line invoice processed

## Solution

```bash
k -n des-workloads-01 create job invoice-batch --image=busybox:1.36 \
  --dry-run=client -o yaml -- sh -c "echo invoice processed" > job.yaml
vim job.yaml          # add the three lines under spec
k -n des-workloads-01 apply -f job.yaml
k -n des-workloads-01 get job invoice-batch -w
k -n des-workloads-01 logs -l batch.kubernetes.io/job-name=invoice-batch
```

The manifest after the edit:

```yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: invoice-batch
spec:
  completions: 6
  parallelism: 3
  backoffLimit: 2
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: invoice-batch
        image: busybox:1.36
        command: ["sh", "-c", "echo invoice processed"]
```

Why it works: a Job creates Pods and counts the ones that exit with code 0. `completions` is the number of successes it needs before it is `Complete`, `parallelism` is how many Pods it keeps running at once (here two rounds of three), and `backoffLimit` is how many failures it tolerates before it marks itself `Failed`. The Pods must not restart forever, which is why a Job only accepts `restartPolicy: Never` or `OnFailure`. Finished Pods are kept, so their logs can still be read; the label `batch.kubernetes.io/job-name` that the Job puts on them selects all of them.
