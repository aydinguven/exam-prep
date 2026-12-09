---
id: des-workloads-04
title: Replace a lone Pod with the right controller
domain: design
competency: des-workloads
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Workloads
    url: https://kubernetes.io/docs/concepts/workloads/
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
  - label: Pods
    url: https://kubernetes.io/docs/concepts/workloads/pods/
---

## Task

In namespace `des-workloads-04`, a colleague started the thumbnail service as a single Pod named `thumbnailer`. Nothing looks after that Pod: when it is deleted or its node fails, the service is gone.

The service is stateless. What it needs is:

- `3` identical, interchangeable replicas that need no stable name and no storage of their own
- a replica that disappears is replaced automatically
- a new image version can later be rolled out step by step and rolled back

Replace the Pod with the workload resource that fits this need. Name the new object `thumbnailer`. Its Pods must:

- carry the labels `app=thumbnailer` and `tier=media`
- run the same image as the existing Pod, with the same environment variable

When all 3 replicas are ready, delete the original Pod `thumbnailer`.

## Hints

### Hint

Read what the Pod runs before you replace it: `kubectl -n des-workloads-04 get pod thumbnailer -o yaml` shows the image, the environment variable and the labels. Then compare the need with the workload resources: only one of them offers replicas, automatic replacement, rolling updates and rollbacks for Pods without identity.

### Hint

It is a Deployment. `kubectl create deployment thumbnailer --image=<image> --replicas=3 --dry-run=client -o yaml` gives a manifest in which the Pods already have the label `app=thumbnailer`. The second label goes under `spec.template.metadata.labels`, the variable under the container's `env`.

### Hint

You can also create the Deployment first and add the variable afterwards with `kubectl set env deployment/thumbnailer QUALITY=85`. Do not try to change `spec.selector` later: it is immutable. Finish with `kubectl -n des-workloads-04 delete pod thumbnailer`: a Pod whose name has no random suffix is the bare one.

## Checks

- Deployment thumbnailer exists with 3 replicas
- Its Pod template has the labels app=thumbnailer and tier=media
- Its Pods run image nginx:1.27
- All 3 replicas are ready
- A Pod of the Deployment has the environment variable QUALITY set to 85
- The bare Pod thumbnailer no longer exists

## Solution

```bash
k -n des-workloads-04 get pod thumbnailer -o yaml | grep -A12 'containers:'
k -n des-workloads-04 create deployment thumbnailer --image=nginx:1.27 --replicas=3 \
  --dry-run=client -o yaml > deploy.yaml
vim deploy.yaml       # add the tier label to the Pod template and the env variable
```

The manifest after the edit:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: thumbnailer
  labels:
    app: thumbnailer
spec:
  replicas: 3
  selector:
    matchLabels:
      app: thumbnailer
  template:
    metadata:
      labels:
        app: thumbnailer
        tier: media
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        env:
        - name: QUALITY
          value: "85"
```

```bash
k -n des-workloads-04 apply -f deploy.yaml
k -n des-workloads-04 rollout status deployment/thumbnailer
k -n des-workloads-04 delete pod thumbnailer
k -n des-workloads-04 get pods -o wide
```

Why it works: a bare Pod is a single object that nobody recreates. A Deployment owns a ReplicaSet, which keeps the requested number of Pods alive from a template, and the Deployment adds rolling updates and rollbacks on top. The other controllers do not fit: a StatefulSet is for replicas with a stable name and their own storage, a DaemonSet runs one Pod per node instead of a chosen number, and a Job is for work that ends. The selector only has to match a subset of the Pod labels, so `app=thumbnailer` is enough while the Pods carry `tier=media` as well. The old Pod also has the label `app=thumbnailer`, but the ReplicaSet does not adopt it, because its own selector includes a `pod-template-hash` label that the old Pod lacks. That is why the old Pod has to be deleted by hand.
