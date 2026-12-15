---
id: env-config-04
title: Tell a container where it runs
domain: environment
competency: env-config
host: cp1
minutes: 7
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Expose Pod information to containers through environment variables
    url: https://kubernetes.io/docs/tasks/inject-data-application/environment-variable-expose-pod-information/
  - label: Downward API
    url: https://kubernetes.io/docs/concepts/workloads/pods/downward-api/
---

## Task

In namespace `env-config-04` the Deployment `api` has one container, `api`. The application writes its Pod's name into every log line and sizes its cache from its memory limit, and it expects both as environment variables.

Change the Deployment so that the container `api` has these variables. Their values must come from the Pod itself, not from fixed text:

| Variable | Value |
|---|---|
| `POD_NAME` | the name of the Pod |
| `POD_NAMESPACE` | the namespace of the Pod |
| `NODE_NAME` | the name of the node the Pod runs on |
| `MEMORY_LIMIT` | the memory limit of the container `api` |

Do not change the image, the replicas or the resources.

## Hints

### Hint

A value that is only known when the Pod runs cannot be typed into `value:`. An `env` entry can take it from the Pod with `valueFrom`, the same field that reads a ConfigMap key.

### Hint

Fields of the Pod come from `valueFrom.fieldRef.fieldPath`, for example `metadata.name`. A request or limit comes from `valueFrom.resourceFieldRef` with `containerName` and `resource`, for example `limits.memory`.

### Hint

No command writes these entries. Use `kubectl -n env-config-04 edit deployment api` and add them under `env` of the container. Then check with `kubectl -n env-config-04 exec deploy/api -- printenv POD_NAME NODE_NAME MEMORY_LIMIT`.

## Checks

- POD_NAME comes from the Pod field metadata.name
- POD_NAMESPACE comes from the Pod field metadata.namespace
- NODE_NAME comes from the Pod field spec.nodeName
- MEMORY_LIMIT comes from the memory limit of the container api
- In a running Pod of the Deployment, POD_NAME equals the name of that Pod

## Solution

```bash
k -n env-config-04 edit deployment api
```

Add this under the container `api`:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: env-config-04
  labels:
    app: api
spec:
  replicas: 1
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      containers:
      - name: api
        image: nginx:1.27
        resources:
          requests:
            memory: 64Mi
          limits:
            memory: 128Mi
        env:
        - name: POD_NAME
          valueFrom:
            fieldRef:
              fieldPath: metadata.name
        - name: POD_NAMESPACE
          valueFrom:
            fieldRef:
              fieldPath: metadata.namespace
        - name: NODE_NAME
          valueFrom:
            fieldRef:
              fieldPath: spec.nodeName
        - name: MEMORY_LIMIT
          valueFrom:
            resourceFieldRef:
              containerName: api
              resource: limits.memory
```

```bash
k -n env-config-04 rollout status deployment/api
k -n env-config-04 exec deploy/api -- printenv POD_NAME POD_NAMESPACE NODE_NAME MEMORY_LIMIT
```

Why it works: this is the downward API. `fieldRef` reads a field of the Pod object at the moment the container starts, so every replica gets its own name and node. `resourceFieldRef` reads a request or limit of a container, here `128Mi`, which arrives as the number of bytes, `134217728`. Like every environment variable the values are fixed when the container starts, which is fine here: a Pod never changes its name or its node.
