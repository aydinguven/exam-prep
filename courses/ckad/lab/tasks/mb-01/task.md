---
id: mb-01
title: Run a batch import as a Job
domain: design
competency: des-workloads
host: cp1
minutes: 5
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Jobs
    url: https://kubernetes.io/docs/concepts/workloads/controllers/job/
  - label: Automatic cleanup for finished Jobs
    url: https://kubernetes.io/docs/concepts/workloads/controllers/ttlafterfinished/
---

## Task

In namespace `mb-01`, create a Job named `route-import`:

- image `busybox:1.36`, command `sh -c "echo route batch imported"`
- the Job is complete when `6` Pods have finished successfully
- at most `3` of its Pods run at the same time
- failed Pods are retried at most `2` times before the Job is marked as failed
- the finished Job is deleted automatically `86400` seconds after it has finished

Let the Job run until it is complete.

## Hints

### Hint

`kubectl create job <name> --image=<image> --dry-run=client -o yaml -- <command>` writes the skeleton. The four numbers have no flags: add them to the YAML before you apply it.

### Hint

All four fields sit directly under the Job's `spec`, next to `template`. `kubectl explain job.spec` lists them: look for the ones about completions, parallel Pods, the retry limit and the time to live after the Job has finished.

### Hint

The fields are `completions`, `parallelism`, `backoffLimit` and `ttlSecondsAfterFinished`. Watch the result with `kubectl -n mb-01 get job route-import -w` until it shows `6/6`.

## Checks

- Job route-import runs image busybox:1.36
- The Job has completions 6 and parallelism 3
- The Job has backoffLimit 2 and ttlSecondsAfterFinished 86400
- The Job finished with 6 successful Pods
- A Pod of the Job logged the line route batch imported

## Solution

```bash
k -n mb-01 create job route-import --image=busybox:1.36 --dry-run=client -o yaml \
  -- sh -c "echo route batch imported" > job.yaml
vim job.yaml        # add the four fields under spec
k apply -f job.yaml
k -n mb-01 get job route-import -w
k -n mb-01 logs job/route-import
```

The finished manifest:

```yaml
apiVersion: batch/v1
kind: Job
metadata:
  name: route-import
  namespace: mb-01
spec:
  completions: 6
  parallelism: 3
  backoffLimit: 2
  ttlSecondsAfterFinished: 86400
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: route-import
        image: busybox:1.36
        command: ["sh", "-c", "echo route batch imported"]
```

Why it works: a Job starts Pods until `completions` of them have exited with code 0, and never runs more than `parallelism` at once, so here it runs two rounds of three. `backoffLimit` is the number of retries after failed Pods before the Job gives up. `ttlSecondsAfterFinished` lets the TTL controller delete the Job and its Pods that long after it has finished; without the field a finished Job stays until someone deletes it. The Pod template of a Job needs `restartPolicy: Never` or `OnFailure`, which `kubectl create job` sets for you.
