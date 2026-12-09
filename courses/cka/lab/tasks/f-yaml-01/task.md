---
id: f-yaml-01
title: Repair a broken manifest
domain: foundations
competency: f-yaml
host: cp1
minutes: 7
difficulty: 1
kind: troubleshoot
snapshot: false
docs:
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
  - label: Objects in Kubernetes
    url: https://kubernetes.io/docs/concepts/overview/working-with-objects/
  - label: Define environment variables for a container
    url: https://kubernetes.io/docs/tasks/inject-data-application/define-environment-variable-container/
---

## Task

A colleague left the manifest `/opt/cka/f-yaml-01/app.yaml`. It is meant to create a Deployment named `app` in namespace `f-yaml-01` with `2` replicas of `nginx:1.27`, whose container `web` has the environment variable `APP_PORT` set to `8080`.

`kubectl apply` rejects the file. It contains **three** mistakes.

Correct the file in place and apply it. Do not change names, image, replica count or the variable; only repair what is wrong. Both replicas must become ready.

## Hints

### Hint

Let kubectl find the mistakes for you, one at a time: run `kubectl apply -f /opt/cka/f-yaml-01/app.yaml`, read the message, fix that one thing, run it again. The first message names a line number.

### Hint

"mapping values are not allowed in this context" is an indentation problem on or just above the named line: keys of the same list item must start in the same column. "no matches for kind" means `apiVersion` and `kind` do not belong together; `kubectl api-resources | grep -i deployment` shows the right group and version.

### Hint

The last message says a number cannot be put into a field of type string. Environment variable values are always strings, so a value that looks like a number needs quotes: `value: "8080"`.

## Checks

- The file /opt/cka/f-yaml-01/app.yaml is accepted by the API server
- Deployment app has 2 ready replicas of nginx:1.27
- Container web has the environment variable APP_PORT=8080

## Solution

```bash
cd /opt/cka/f-yaml-01
k apply -f app.yaml      # yaml: line 20: mapping values are not allowed in this context (the line number may be off by one)
vim app.yaml
```

Three edits:

```text
line 1    apiVersion: v1               ->  apiVersion: apps/v1
line 20            image: nginx:1.27   ->  move left so "image" is directly under "name" (8 spaces)
line 23             value: 8080        ->  value: "8080"
```

```bash
k apply -f app.yaml
k -n f-yaml-01 rollout status deployment/app
k -n f-yaml-01 exec deploy/app -- env | grep APP_PORT
```

Why it works: the three mistakes are of three different kinds, and kubectl reports them in this order. First the file must be valid YAML: `image` was indented one space deeper than its sibling `name`, so the parser could not tell which map it belongs to. Then the type must exist: Deployment lives in the API group `apps`, so its `apiVersion` is `apps/v1`, not `v1`. Finally every field must have the right type: YAML reads a bare `8080` as a number, but `env[].value` is a string, so it must be quoted. Fixing and re-applying one message at a time is faster than trying to spot everything by eye.
