---
id: base-objects-01
title: Relabel and annotate a set of Pods
domain: foundations
competency: base-objects
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: Labels and selectors
    url: https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/
  - label: Annotations
    url: https://kubernetes.io/docs/concepts/overview/working-with-objects/annotations/
  - label: kubectl label
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_label/
---

## Task

Namespace `base-objects-01` holds six Pods that carry the labels `app` and `env`; some also carry `canary`. Change their metadata as follows. Do not delete or recreate any Pod.

1. Add the label `tier=backend` to every Pod whose `app` label is `worker` or `db`, and to no other Pod.
2. Every Pod that has `env=staging` must have `env=qa` instead. Pods with `env=prod` keep that value.
3. Remove the label `canary` from every Pod that has it.
4. Add the annotation `owner=payments` to every Pod with the label `app=api`, and to no other Pod.

## Hints

### Hint

Start by looking: `kubectl -n base-objects-01 get pods --show-labels`. Both `kubectl label` and `kubectl annotate` accept `-l <selector>` in place of a Pod name, so one command can change every Pod that matches.

### Hint

A selector can say "one of these values": `-l 'app in (worker,db)'`, with quotes because of the space and the parentheses. Changing the value of a label that already exists is refused unless you add `--overwrite`.

### Hint

A key followed by a minus sign removes it: `kubectl label pods -l canary canary-`. The selector `-l canary` (a key without a value) matches every Pod that has the label, whatever its value. Annotations work the same way: `kubectl annotate pods -l app=api owner=payments`.

## Checks

- The selector tier=backend matches exactly the Pods db-1, worker-1 and worker-2
- The selector env=qa matches exactly api-1, api-2 and worker-1, and env=prod still matches exactly api-3, db-1 and worker-2
- The selector !canary matches all six Pods, so none carries the label canary
- The annotation owner=payments is on api-1, api-2 and api-3 and on no other Pod

## Solution

```bash
k config set-context --current --namespace=base-objects-01
k get pods --show-labels

k label pods -l 'app in (worker,db)' tier=backend
k label pods -l env=staging env=qa --overwrite
k label pods -l canary canary-
k annotate pods -l app=api owner=payments

k get pods -L app,env,tier,canary
k get pods -o custom-columns=NAME:.metadata.name,OWNER:.metadata.annotations.owner
k config set-context --current --namespace=default
```

Why it works: labels are key-value pairs on an object, and a selector is a question about them. `kubectl label` and `kubectl annotate` take a selector, so each of the four changes is one command on a set of Pods instead of one command per Pod. `app in (worker,db)` is a set-based selector; two commands with `-l app=worker` and `-l app=db` give the same result. An existing label is protected against accidental changes, which is why the second command needs `--overwrite`. `canary-` removes the key, and the check then uses `!canary`, the selector for "does not have this key". Annotations are stored next to labels but cannot be used in a selector: to see them you print the field, as the last `get` does.
