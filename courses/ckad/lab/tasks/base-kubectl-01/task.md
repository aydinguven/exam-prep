---
id: base-kubectl-01
title: Start a Pod with one command
domain: foundations
competency: base-kubectl
host: cp1
minutes: 4
difficulty: 1
kind: build
snapshot: false
docs:
  - label: kubectl run
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_run/
  - label: kubectl quick reference
    url: https://kubernetes.io/docs/reference/kubectl/quick-reference/
---

## Task

In namespace `base-kubectl-01`, create a Pod named `cache` with a single container:

- image `redis:7`
- labels `app=cache` and `tier=backend` (other labels are allowed)
- environment variable `CACHE_MODE` with the value `volatile`
- container port `6379`

The Pod must be Running and Ready. Try to do it with one command and without writing a YAML file.

## Hints

### Hint

`kubectl run` creates one Pod. `kubectl run -h` prints examples at the top: three of them show the flags you need here.

### Hint

Labels go into one flag as a comma-separated list: `--labels=key1=value1,key2=value2`. An environment variable is `--env=NAME=value`. The port of the container is `--port=<number>`.

### Hint

Name the namespace in the command: `kubectl -n base-kubectl-01 run cache --image=redis:7 ...`. Look at the result with `kubectl -n base-kubectl-01 get pod cache --show-labels`.

## Checks

- Pod cache has a single container with image redis:7
- Pod cache has the labels app=cache and tier=backend
- The container declares container port 6379
- Pod cache is Ready
- Inside the container the variable CACHE_MODE has the value volatile

## Solution

```bash
k -n base-kubectl-01 run cache --image=redis:7 \
  --labels=app=cache,tier=backend \
  --env=CACHE_MODE=volatile \
  --port=6379

k -n base-kubectl-01 get pod cache --show-labels
k -n base-kubectl-01 exec cache -- printenv CACHE_MODE
```

Why it works: `kubectl run` builds a Pod object from its flags and sends it to the API server. `--labels` replaces the label `run=cache` that `kubectl run` would set by itself. `--env` becomes an entry in the container's `env` list and `--port` becomes a `containerPort` entry in its `ports` list. Labels can still be repaired afterwards with `kubectl label`. The environment and the ports of a running Pod cannot be changed: if one of them is wrong, delete the Pod (`k -n base-kubectl-01 delete pod cache --now`) and run the command again.
