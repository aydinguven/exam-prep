---
id: f-kubectl-02
title: Generate a Deployment manifest, edit it, apply it
domain: foundations
competency: f-kubectl
host: cp1
minutes: 6
difficulty: 1
kind: build
snapshot: false
docs:
  - label: kubectl quick reference
    url: https://kubernetes.io/docs/reference/kubectl/quick-reference/
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
---

## Task

Produce a manifest file and create a Deployment from it.

1. Write a Deployment manifest to `/opt/cka/f-kubectl-02/api.yaml`. Do not type it by hand: let `kubectl` generate it.
   - name `api`, namespace `f-kubectl-02`
   - image `httpd:2.4`
   - `2` replicas
2. In the file, change the name of the container to `server`.
3. Create the Deployment from the file.

The directory `/opt/cka/f-kubectl-02/` already exists and is writable by you. When you finish, the file must still be there and both replicas must be ready.

## Hints

### Hint

Any `kubectl create` command prints the object instead of creating it when you add `--dry-run=client -o yaml`. Send that output to the file with `>`.

### Hint

`kubectl create deployment api --image=httpd:2.4 --replicas=2` has no flag for the container name; it names the container after the image (`httpd`). That is the one line to change in vim: look under `spec.template.spec.containers`.

### Hint

`kubectl -n f-kubectl-02 apply -f /opt/cka/f-kubectl-02/api.yaml`. Without `-n`, a file that has no `namespace:` line in its metadata goes to the `default` namespace.

## Checks

- File /opt/cka/f-kubectl-02/api.yaml is a valid Deployment manifest named api
- In the file the container is named server and uses image httpd:2.4
- Deployment api in the cluster has a container named server with image httpd:2.4
- Deployment api has 2 ready replicas

## Solution

```bash
k -n f-kubectl-02 create deployment api --image=httpd:2.4 --replicas=2 \
  --dry-run=client -o yaml > /opt/cka/f-kubectl-02/api.yaml

vim /opt/cka/f-kubectl-02/api.yaml
#   under spec.template.spec.containers change
#     name: httpd
#   to
#     name: server

k -n f-kubectl-02 apply -f /opt/cka/f-kubectl-02/api.yaml
k -n f-kubectl-02 rollout status deployment/api
k -n f-kubectl-02 get deploy api -o wide
```

Why it works: `--dry-run=client` makes kubectl build the object locally without sending it, and `-o yaml` prints it, so the command becomes a manifest generator. Passing `-n f-kubectl-02` again on `apply` guarantees the Deployment lands in the right namespace whether or not the generated `metadata` contains one. The container name is one of many fields that no flag can set, which is why the generate, edit, apply routine is the standard exam workflow. The extra lines kubectl generates (such as `resources: {}` and `status: {}`) are harmless; leave them.
