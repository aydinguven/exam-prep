---
id: f-kubectl-03
title: Extract facts about Pods into files
domain: foundations
competency: f-kubectl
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
---

## Task

Namespace `f-kubectl-03` contains four Pods. Without changing them, write the following to files in `/opt/cka/f-kubectl-03/` (the directory exists and is writable by you):

1. `by-age.txt`: the names of all Pods in the namespace, one per line, **oldest first**. Names only, no header line.
2. `images.txt`: one line per Pod with the Pod name, then whitespace, then the image of its container. No header line. The order of the lines does not matter.
3. `node.txt`: only the name of the node on which Pod `charlie` runs.

## Hints

### Hint

Three output tools cover this: `--sort-by=<path>` orders a list, `-o custom-columns=HEADER:<path>,...` builds your own table, and `-o jsonpath='{<path>}'` prints a single field. The paths are what you see in `kubectl get pod <name> -o yaml`.

### Hint

The creation time of an object is `.metadata.creationTimestamp`; sorting by it puts the oldest first. `--no-headers` removes the header line from table output. The image is at `.spec.containers[0].image` and the node at `.spec.nodeName`.

### Hint

For the first file: `kubectl -n f-kubectl-03 get pods --sort-by=.metadata.creationTimestamp -o custom-columns=NAME:.metadata.name --no-headers > /opt/cka/f-kubectl-03/by-age.txt`. The other two follow the same pattern.

## Checks

- by-age.txt lists the four Pod names, oldest first
- images.txt has one line per Pod with its name and image
- node.txt contains the node on which Pod charlie runs

## Solution

```bash
cd /opt/cka/f-kubectl-03
k config set-context --current --namespace=f-kubectl-03

k get pods --sort-by=.metadata.creationTimestamp \
  -o custom-columns=NAME:.metadata.name --no-headers > by-age.txt

k get pods -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[0].image \
  --no-headers > images.txt

k get pod charlie -o jsonpath='{.spec.nodeName}' > node.txt

cat by-age.txt images.txt node.txt
k config set-context --current --namespace=default
```

Why it works: every object is a tree of fields, and these three options all take a path into that tree. `--sort-by` orders the list by the field (ascending, so the earliest timestamp comes first), `custom-columns` prints the chosen fields as a table, and `jsonpath` prints the raw value of one field. The Pods were created in an order that is not alphabetical, so the default listing, which sorts by name, gives the wrong answer for the first file. A jsonpath alternative for the second file is `-o jsonpath='{range .items[*]}{.metadata.name}{" "}{.spec.containers[0].image}{"\n"}{end}'`.
