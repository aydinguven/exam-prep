---
id: base-kubectl
title: kubectl fluency
domain: foundations
competency: base-kubectl
order: 2
minutes: 25
---

## The idea

The exam is two hours of typing `kubectl`. Nearly every task is one of three moves: find something out, create an object, change an object. For each move there is a fast way that needs no hand-written YAML. Learn those and time stops being your problem.

Two rules carry you through. Let kubectl write the YAML (`--dry-run=client -o yaml`). And when you forget a flag, ask kubectl (`-h`), not your memory.

## Work in the right place

A **context** is a saved combination of cluster, user and default namespace. Exam tasks begin by telling you where to work; do that first, every time.

```bash
kubectl config get-contexts                                # the star marks the current one
kubectl config use-context <name>                          # switch cluster
kubectl config set-context --current --namespace=shop      # make shop your default namespace
kubectl config view --minify | grep namespace:             # which namespace am I in?
```

`-n shop` on a single command overrides the default. `-A` lists across all namespaces.

## Find things out

```bash
kubectl get pods -o wide                         # adds Pod IP and node
kubectl get pods --show-labels
kubectl get pods -l app=web,tier!=cache          # label selector; the comma means "and"
kubectl get pods --field-selector status.phase=Running   # select on a field instead of a label
kubectl get pods -L app                          # the label as an extra column
kubectl get pods --sort-by=.metadata.creationTimestamp      # oldest first
kubectl get pod web -o yaml                      # the whole object
kubectl get pod web -o jsonpath='{.status.podIP}'           # one field
kubectl get pods -o jsonpath='{.items[*].metadata.name}'    # that field for every item
kubectl get pods -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[0].image
kubectl get pods -o name                         # pod/web, one per line
```

An object is a tree of fields. `-o yaml` shows the tree; `jsonpath`, `custom-columns` and `--sort-by` all take a path into it. A list of objects sits under `.items`, and `[*]` means every element. When a task says "write the name of ... to a file", build the path from the YAML output and end the command with `> file`.

| You need | Use |
|---|---|
| Why a Pod is not running | `kubectl describe pod <name>`: state, restarts and events in one screen |
| The name or meaning of a field | `kubectl explain pod.spec.containers.ports` |
| The whole tree of fields, to search in | `kubectl explain deployment --recursive \| less`, then `/` to search |
| The short name or API version of a type | `kubectl api-resources` |
| The flags of a command | `kubectl create deployment -h`: the examples at the top are usually the answer |

`-h` and `explain` are the manual you carry into the exam. They are faster than a browser.

## Create and change with commands

```bash
kubectl run web --image=nginx:1.27 --port=80 --labels=app=web,tier=front --env=MODE=demo
kubectl create deployment api --image=nginx:1.27 --replicas=3 --port=80
kubectl create namespace shop
kubectl create configmap settings --from-literal=COLOR=blue
kubectl expose deployment api --port=8080 --target-port=80      # a Service in front of the Pods
kubectl run tmp --image=busybox:1.36 --rm -it --restart=Never -- wget -qO- http://api:8080

kubectl scale deployment api --replicas=5
kubectl set image deployment/api nginx=nginx:1.28               # <container>=<image>
kubectl set env deployment/api MODE=prod
kubectl label pod web release=stable
kubectl label pod web release=canary --overwrite                # change an existing label
kubectl label pod web release-                                  # remove it
kubectl annotate pod web owner=team-a
kubectl edit deployment api                                     # open the live object in vim
kubectl patch deployment api -p '{"spec":{"replicas":2}}'       # change one field without an editor
kubectl wait --for=condition=Ready pod/web --timeout=60s        # block until it is true
```

`kubectl patch -p` takes the changed part of the object as JSON and merges it in. `kubectl wait` returns when the condition holds or fails after the timeout (30 seconds by default). It also takes `-l app=web` in place of a name, and `--for=delete` to wait until an object is gone.

`kubectl run` makes one Pod. Everything after ` -- ` is passed to the container. `kubectl create <type>` exists for most types you need: `kubectl create -h` lists them.

## Generate, edit, apply

Flags cannot express everything: a second container, a probe, a volume. Then let kubectl write the skeleton and edit that.

```bash
kubectl create deployment api --image=nginx:1.27 --replicas=3 --dry-run=client -o yaml > api.yaml
kubectl run web --image=nginx:1.27 --dry-run=client -o yaml > web.yaml
vim api.yaml
kubectl apply -f api.yaml
```

`--dry-run=client` builds the object without sending it, and `-o yaml` prints it. What the first command writes to `api.yaml` is this, plus a few empty lines such as `resources: {}` and `status: {}` that you can leave alone:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  labels:
    app: api
spec:
  replicas: 3
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      containers:
      - name: nginx          # named after the image; no flag sets it
        image: nginx:1.27
```

`kubectl apply -f` creates the object, or updates it when it already exists. `kubectl apply -f api.yaml --dry-run=server` asks the API server to check the file without changing anything.

## Replace and delete fast

Most fields of a running Pod cannot be changed (image is the main exception). `apply` then answers with "Forbidden: pod updates may not change fields". The Pod has to be deleted and created again:

```bash
kubectl get pod web -o yaml > web.yaml       # if you have no file yet
vim web.yaml
kubectl replace --force -f web.yaml          # delete and recreate in one step

kubectl delete pod web --force --grace-period=0     # do not wait for the shutdown
kubectl delete pod web --now                        # short grace period, also fast
kubectl delete -f api.yaml                          # everything the file defines
```

A normal delete waits up to 30 seconds for the container to stop. In the exam that wait is wasted time on test Pods, so force it. Deployments do not need this: change the Deployment (`edit`, `set`, `apply`) and it replaces its own Pods.

## Exam traps

- Wrong namespace. Check it at the start of every task; an object in `default` scores nothing.
- `kubectl run` labels the Pod `run=<name>`, `kubectl create deployment` labels its Pods `app=<name>`. Use the right one in selectors.
- `kubectl create` fails if the object exists; `kubectl apply` updates it. After editing a file, use `apply`.
- `kubectl edit` on a Pod refuses most changes but saves your attempt to a file in `/tmp` and prints its path. Finish with `kubectl replace --force -f <that file>`.
- In `jsonpath`, quote the whole expression with single quotes, or the shell eats the braces.
- A manifest with no `namespace:` goes to your current namespace. Pass `-n` to `apply` if you did not set one.

## Find it in the docs

- [kubectl quick reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/)
- [kubectl reference](https://kubernetes.io/docs/reference/kubectl/)
- [JSONPath support](https://kubernetes.io/docs/reference/kubectl/jsonpath/)
- [Managing objects with imperative commands](https://kubernetes.io/docs/tasks/manage-kubernetes-objects/imperative-command/)

## Try it

```bash
kubectl create namespace try-kubectl
kubectl config set-context --current --namespace=try-kubectl

kubectl run web --image=nginx:1.27 --port=80 --labels=app=web,tier=front
kubectl create deployment api --image=httpd:2.4 --replicas=2
kubectl get pods -o wide --show-labels
kubectl get pods --sort-by=.metadata.creationTimestamp -o custom-columns=NAME:.metadata.name,NODE:.spec.nodeName
kubectl get pod web -o jsonpath='{.spec.containers[0].image}'; echo
kubectl explain pod.spec.containers.ports

kubectl run web2 --image=nginx:1.27 --dry-run=client -o yaml > web2.yaml
kubectl apply -f web2.yaml
kubectl label pod web2 tier=front
kubectl get pods -l tier=front
kubectl delete pod web2 --force --grace-period=0

kubectl config set-context --current --namespace=default
kubectl delete namespace try-kubectl
rm web2.yaml
```

Then do the three tasks for this topic.
