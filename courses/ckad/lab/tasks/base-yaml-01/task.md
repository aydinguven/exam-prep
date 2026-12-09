---
id: base-yaml-01
title: Repair a manifest that will not apply
domain: foundations
competency: base-yaml
host: cp1
minutes: 8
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

A teammate left the manifest `/opt/ckad/base-yaml-01/app.yaml` and went on holiday. It is meant to create this:

- a Deployment named `notes` in namespace `base-yaml-01` with `2` replicas
- one container named `web` with image `httpd:2.4`
- the container declares container port `80`
- the container has the environment variable `CACHE_TTL` with the value `300`

`kubectl apply` refuses the file. It contains **four** mistakes.

Repair the file in place and apply it. Do not add, remove or rename anything that is correct: only repair what is wrong. Both replicas must become ready.

## Hints

### Hint

Do not hunt by eye. Run `kubectl apply -f /opt/ckad/base-yaml-01/app.yaml`, read the message, repair that one thing, run it again. The first message comes from the YAML parser and names a line number, which can be one line off. `:set number` in vim shows line numbers.

### Hint

A parser message means the indentation is wrong at the line it names or right next to it: keys of the same map must start in the same column, so compare each key with its siblings above. Once the file parses, the API server checks the fields. "unknown field" is a field name that does not exist: compare it with `kubectl explain deployment.spec`. A message that an "object" cannot go into a field whose type starts with `[]` means a list was written without the `- ` in front of its item.

### Hint

The last kind of message says a "number" cannot go into a field of type "string". The value of an environment variable is always a string, so a value that looks like a number needs quotes: `value: "300"`. In total you change four lines: 9, 17, 22 and 25.

## Checks

- The file /opt/ckad/base-yaml-01/app.yaml is accepted by the API server
- Deployment notes has 2 replicas of httpd:2.4 and both are ready
- Container web declares container port 80
- Container web has the environment variable CACHE_TTL with the value 300

## Solution

```bash
cd /opt/ckad/base-yaml-01
k apply -f app.yaml      # read the message, repair, repeat
vim app.yaml
```

The four repairs:

```text
line 9     replica: 2                ->    replicas: 2
line 17    "spec:" with 5 spaces     ->  "spec:" with 4 spaces, in the same column as "metadata:" on line 14
line 22    containerPort: 80         ->  - containerPort: 80
line 25    value: 300                ->    value: "300"
```

The repaired file:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: notes
  namespace: base-yaml-01
  labels:
    app: notes
spec:
  replicas: 2
  selector:
    matchLabels:
      app: notes
  template:
    metadata:
      labels:
        app: notes
    spec:
      containers:
      - name: web
        image: httpd:2.4
        ports:
        - containerPort: 80
        env:
        - name: CACHE_TTL
          value: "300"
```

```bash
k apply -f app.yaml
k -n base-yaml-01 rollout status deployment/notes
k -n base-yaml-01 get deployment notes
```

Why it works: a manifest is checked in two stages. First it must be valid YAML. On line 17, `spec:` was one space too far to the right: it no longer lined up with its sibling `metadata:`, and it was not deep enough to be a child of it either, so the parser gave up. After that the API server compares every field with the type it expects. `replica` is not a field of a Deployment (`replicas` is), `ports` is a list so each entry starts with `- `, and `env[].value` is a string so a bare `300`, which YAML reads as a number, must be quoted. `containerPort: 80` and `replicas: 2` stay unquoted because those fields are numbers. Repairing one message at a time is faster and safer than trying to spot everything at once.
