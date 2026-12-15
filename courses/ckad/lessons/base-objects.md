---
id: base-objects
title: "Core objects: Pods, labels and namespaces"
domain: foundations
competency: base-objects
order: 4
minutes: 20
---

## The idea

Three things appear in almost every exam task. A **Pod** is what runs: one or more containers started from images. **Labels** are tags on objects, and they are how everything in Kubernetes finds everything else: a Deployment finds its Pods by label, and so does a Service. A **namespace** is the folder an object lives in.

Know the handful of Pod fields below, and understand that objects are tied together by labels and not by names, and most of the exam becomes variations on a theme.

## The Pod spec essentials

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: greeter
  namespace: shop
  labels:
    app: greeter
    tier: backend
  annotations:
    owner: "team-payments"
spec:
  restartPolicy: OnFailure           # Always (default), OnFailure or Never
  containers:
  - name: main
    image: busybox:1.36
    command: ["/bin/sh", "-c"]       # replaces the image's ENTRYPOINT
    args: ["echo $(GREETING) from $HOSTNAME; sleep 3600"]   # replaces the image's CMD
    env:
    - name: GREETING
      value: "hello"                 # always a string
    ports:
    - containerPort: 8080            # documentation: the port the app listens on
```

| Field | What to remember |
|---|---|
| `image` | Always write the tag. Without one you get `latest`. |
| `command`, `args` | Two lists of strings. The container runs `command` followed by `args`. |
| `env` | A list of `name` and `value` pairs. `$(NAME)` in `command` or `args` is filled in by Kubernetes before the container starts. |
| `ports` | Informational. Leaving it out does not close the port, but Services and people read it. |
| `restartPolicy` | Set once for the whole Pod, under `spec`. That is the form tasks ask for. A single container can override it since v1.35 (beta). |

Which of `command` and `args` you set decides what runs:

| You set | The container runs |
|---|---|
| neither | the image's ENTRYPOINT and CMD |
| only `args` | the image's ENTRYPOINT with your `args` |
| only `command` | your `command`; the image's CMD is ignored |
| both | your `command` with your `args` |

`kubectl run x --image=busybox:1.36 -- a b` fills `args`; with `--command -- a b` it fills `command`. To set both, generate the YAML and edit it. Shell features (pipes, `;`, `$VAR`) only work if the command is a shell: `["/bin/sh", "-c"]` with the script as a single `args` item.

`restartPolicy` says what the kubelet does when a container exits. `Always` suits servers and is what Deployments require. `Never` and `OnFailure` suit a Pod that does one job and stops: it ends as `Completed` (phase `Succeeded`) and its log stays readable. `kubectl run --restart=Never` sets it.

Almost nothing in a running Pod can be changed. To change the command, env or ports, delete the Pod and create it again (`kubectl replace --force -f pod.yaml`).

## Labels and selectors

A label is a `key: value` pair in `metadata.labels`. You pick both. A **selector** is a question about labels.

```bash
kubectl get pods --show-labels
kubectl get pods -l app=greeter                  # equal
kubectl get pods -l app=greeter,tier!=cache      # the comma means "and"
kubectl get pods -l 'tier in (backend,cache)'    # one of these values
kubectl get pods -l tier                         # has the key, any value
kubectl get pods -l '!tier'                      # does not have the key

kubectl label pod greeter release=stable
kubectl label pod greeter release=canary --overwrite    # change an existing value
kubectl label pod greeter release-                      # remove the label
kubectl label pods -l app=greeter team=blue             # every Pod the selector matches
```

**Annotations** sit next to labels and look the same, but nothing can select on them. They hold notes for people and tools: an owner, a change reason, a setting some controller reads. Values may be long and contain spaces. The commands mirror the label ones: `kubectl annotate pod greeter owner=team-payments`, `--overwrite` to change, `owner-` to remove. `kubectl describe pod greeter` shows both.

## How Deployments and Services find Pods

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
spec:
  replicas: 2
  selector:
    matchLabels:
      app: web             # 1. the Deployment owns Pods with this label
  template:
    metadata:
      labels:
        app: web           # 2. the label every Pod it creates gets: must satisfy 1
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
---
apiVersion: v1
kind: Service
metadata:
  name: web
spec:
  selector:
    app: web               # 3. the Service sends traffic to Pods with this label
  ports:
  - port: 80
    targetPort: 80
```

Nothing here refers to a Pod by name. The Service does not know the Deployment exists: it selects Pods, whoever made them. Two consequences worth remembering:

- A typo in a selector is not an error. The object is created and simply matches nothing. For a Service, `kubectl get endpointslices -l kubernetes.io/service-name=web` shows the Pod addresses it found; an empty list means the selector and the Pod labels disagree.
- Relabel a Pod of a Deployment so it no longer matches, and the Deployment starts a replacement while the old Pod keeps running on its own.

`kubectl create deployment web` and `kubectl expose deployment web` write matching labels and selectors for you.

## Namespaces

```bash
kubectl get namespaces
kubectl create namespace shop
kubectl -n shop get pods
kubectl get pods -A                                   # all namespaces
kubectl config set-context --current --namespace=shop
kubectl api-resources --namespaced=false              # types that live outside namespaces
```

Pods, Deployments, Services, ConfigMaps and Secrets are namespaced: the name must be unique only inside the namespace, and a selector only sees objects in its own namespace. Nodes, PersistentVolumes, StorageClasses and namespaces themselves are cluster-wide. From another namespace a Service is reached as `<service>.<namespace>`, for example `http://web.shop` (in full `web.shop.svc.cluster.local`). Deleting a namespace deletes everything in it.

## Exam traps

- `command: ["echo hello"]` is one word, a program named "echo hello" that does not exist. Write `["echo", "hello"]`.
- `kubectl label` without `--overwrite` refuses to change an existing label, and so does `kubectl annotate`.
- A Deployment's `selector` cannot be changed after creation. If it is wrong, delete the Deployment and create it again.
- The template labels must include the selector's labels, or the API server rejects the Deployment.
- A Pod with `restartPolicy: Always` whose command finishes ends up in `CrashLoopBackOff`, even when it exits with success. One-shot Pods need `Never` or `OnFailure`.
- A `namespace:` line in a manifest wins over your context, and it conflicts with a different `-n`. Check the file before you apply it.

## Find it in the docs

- [Pods](https://kubernetes.io/docs/concepts/workloads/pods/)
- [Define a command and arguments for a container](https://kubernetes.io/docs/tasks/inject-data-application/define-command-argument-container/)
- [Pod lifecycle: restart policy](https://kubernetes.io/docs/concepts/workloads/pods/pod-lifecycle/)
- [Labels and selectors](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/)
- [Annotations](https://kubernetes.io/docs/concepts/overview/working-with-objects/annotations/)
- [Namespaces](https://kubernetes.io/docs/concepts/overview/working-with-objects/namespaces/)

## Try it

```bash
kubectl create namespace try-objects
kubectl config set-context --current --namespace=try-objects

kubectl run once --image=busybox:1.36 --restart=Never --command -- echo done
kubectl get pod once                     # Completed
kubectl logs once

kubectl create deployment web --image=nginx:1.27 --replicas=2
kubectl expose deployment web --port=80
kubectl get pods --show-labels
kubectl get endpointslices -l kubernetes.io/service-name=web    # two addresses

kubectl label pods -l app=web app=other --overwrite
kubectl get pods --show-labels           # two relabelled Pods and two new ones
kubectl annotate pod once owner=me
kubectl describe pod once | head -n 12

kubectl config set-context --current --namespace=default
kubectl delete namespace try-objects
```

Then do the two tasks for this topic.
