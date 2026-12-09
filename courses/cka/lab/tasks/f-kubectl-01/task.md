---
id: f-kubectl-01
title: Create a Pod with labels and environment variables
domain: foundations
competency: f-kubectl
host: cp1
minutes: 4
difficulty: 1
kind: build
snapshot: false
docs:
  - label: kubectl quick reference
    url: https://kubernetes.io/docs/reference/kubectl/quick-reference/
  - label: kubectl run
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_run/
---

## Task

In namespace `f-kubectl-01`, create a Pod named `web`:

- image `nginx:1.27`
- labels `app=web` and `tier=frontend`
- environment variables `MODE=demo` and `LOG_LEVEL=info`

The Pod must reach the `Running` state and be Ready. Aim to do this with a single command and no YAML file.

## Hints

### Hint

`kubectl run` creates a single Pod. Run `kubectl run --help` and read the examples at the top: two of them show exactly the flags you need.

### Hint

Labels go in one flag, separated by commas: `--labels=key1=value1,key2=value2`. Environment variables use one `--env=NAME=value` flag each.

### Hint

Do not forget the namespace: `kubectl -n f-kubectl-01 run web --image=nginx:1.27 ...`. Check the result with `kubectl -n f-kubectl-01 get pod web --show-labels`.

## Checks

- Pod web runs image nginx:1.27
- Pod web has the labels app=web and tier=frontend
- The container has the environment variable MODE=demo
- The container has the environment variable LOG_LEVEL=info
- Pod web is Ready

## Solution

```bash
k -n f-kubectl-01 run web --image=nginx:1.27 \
  --labels=app=web,tier=frontend \
  --env=MODE=demo --env=LOG_LEVEL=info

k -n f-kubectl-01 get pod web --show-labels
k -n f-kubectl-01 exec web -- env | grep -E 'MODE|LOG_LEVEL'
```

Why it works: `kubectl run` builds a Pod object from its flags and sends it to the API server. `--labels` takes a comma-separated list and replaces the default `run=web` label. `--env` can be repeated; each one becomes an entry in the container's `env` list. Had you forgotten something, a Pod's labels can be fixed afterwards with `kubectl label`, but its environment cannot be changed: you would delete the Pod and run the command again.
