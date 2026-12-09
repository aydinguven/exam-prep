---
id: base-kubectl-03
title: Answer questions about running Pods
domain: foundations
competency: base-kubectl
host: cp1
minutes: 8
difficulty: 1
kind: build
snapshot: false
docs:
  - label: kubectl quick reference
    url: https://kubernetes.io/docs/reference/kubectl/quick-reference/
  - label: JSONPath support
    url: https://kubernetes.io/docs/reference/kubectl/jsonpath/
  - label: Labels and selectors
    url: https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/
---

## Task

Namespace `base-kubectl-03` holds six Pods. Do not change them. Write the answers to these four questions to files in `/opt/ckad/base-kubectl-03/` (the directory exists and is yours to write in):

1. `api-prod.txt`: the names of all Pods that have both the label `tier=api` and the label `env=prod`. Names only, one per line, in any order.
2. `image.txt`: only the image of the container in Pod `ledger`.
3. `newest.txt`: only the name of the Pod that was created last.
4. `nodes.txt`: one line for each of the six Pods, with the Pod name, then whitespace, then the name of the node it runs on. No header line, any order.

## Hints

### Hint

Four output tools cover this. `-l key=value,key2=value2` filters by label. `-o jsonpath='{<path>}'` prints one field. `--sort-by=<path>` orders a list. `-o custom-columns=HEADER:<path>,...` builds your own table. The paths are what you see in `kubectl get pod <name> -o yaml`.

### Hint

The creation time is `.metadata.creationTimestamp`. Sorting by it puts the oldest Pod first, so the newest is the last line: `tail -n 1` keeps only that one. The AGE column is too coarse to tell these Pods apart. The image is at `.spec.containers[0].image` and the node at `.spec.nodeName`. `--no-headers` drops the header line of a table.

### Hint

Names only, without the `pod/` prefix: `kubectl -n base-kubectl-03 get pods -l tier=api,env=prod --no-headers -o custom-columns=NAME:.metadata.name > /opt/ckad/base-kubectl-03/api-prod.txt`. The other three files follow the same pattern.

## Checks

- api-prod.txt lists exactly the Pods billing, cart and mailer
- image.txt contains the image of Pod ledger
- newest.txt contains the name of the Pod that was created last
- nodes.txt has one line per Pod with the Pod name and its node

## Solution

```bash
cd /opt/ckad/base-kubectl-03
k config set-context --current --namespace=base-kubectl-03

k get pods -l tier=api,env=prod --no-headers -o custom-columns=NAME:.metadata.name > api-prod.txt

k get pod ledger -o jsonpath='{.spec.containers[0].image}' > image.txt

k get pods --sort-by=.metadata.creationTimestamp --no-headers \
  -o custom-columns=NAME:.metadata.name | tail -n 1 > newest.txt

k get pods --no-headers -o custom-columns=NAME:.metadata.name,NODE:.spec.nodeName > nodes.txt

cat api-prod.txt image.txt newest.txt nodes.txt
k config set-context --current --namespace=default
```

Why it works: every object is a tree of fields, and all four options take a path into that tree or filter on part of it. A selector with a comma means "and", so `-l tier=api,env=prod` leaves out the `api` Pod in `dev` and the `prod` Pod in tier `data`. `jsonpath` prints the raw value of one field. `--sort-by` orders the list ascending, so the latest `creationTimestamp` is the last line; the default listing is ordered by name and gives a different Pod. `custom-columns` prints the fields you choose as a table, which is the quickest way to get "name and something else" for every object. Setting the namespace on the context saves typing `-n` six times; set it back when you are done, as you would between exam tasks.
