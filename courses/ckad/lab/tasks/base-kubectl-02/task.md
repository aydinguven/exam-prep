---
id: base-kubectl-02
title: Generate a manifest, adjust it, apply it
domain: foundations
competency: base-kubectl
host: cp1
minutes: 7
difficulty: 1
kind: build
snapshot: false
docs:
  - label: kubectl create deployment
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_create/kubectl_create_deployment/
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
  - label: kubectl quick reference
    url: https://kubernetes.io/docs/reference/kubectl/quick-reference/
---

## Task

Do not type a manifest by hand: let `kubectl` generate it, then adjust it.

1. Save a Deployment manifest as `/opt/ckad/base-kubectl-02/shop.yaml`. The Deployment is named `shop`, belongs in namespace `base-kubectl-02` and runs the image `httpd:2.4`.
2. In that file, make sure that:
   - the Deployment runs `3` replicas
   - the container declares container port `80`
   - the Pod template carries the label `tier: web` next to the generated label `app: shop` (leave the selector as it was generated)
3. Create the Deployment from the file.

The directory `/opt/ckad/base-kubectl-02/` exists and is yours to write in. When you finish, the file must still be there and all 3 replicas must be ready.

## Hints

### Hint

Every `kubectl create ...` command prints the object instead of creating it when you add `--dry-run=client -o yaml`. Send the output to the file with `>`.

### Hint

`kubectl create deployment -h` shows a flag for the replica count and one for the container port, so the generator can do two of the three adjustments for you. There is no flag for an extra label: that one is an edit in the file.

### Hint

The labels of the Pods are under `spec.template.metadata.labels`, not under the `metadata` at the top of the file. Add a line `tier: web` there, with the same indentation as `app: shop`. Then `kubectl -n base-kubectl-02 apply -f /opt/ckad/base-kubectl-02/shop.yaml`.

## Checks

- The file /opt/ckad/base-kubectl-02/shop.yaml is a Deployment manifest named shop
- In the file the Deployment has 3 replicas of image httpd:2.4 with container port 80
- In the file the Pod template has the labels app=shop and tier=web
- Deployment shop in the cluster has 3 replicas of image httpd:2.4 with container port 80
- Deployment shop has 3 ready replicas
- The selector app=shop,tier=web finds exactly 3 running Pods

## Solution

```bash
cd /opt/ckad/base-kubectl-02
k -n base-kubectl-02 create deployment shop --image=httpd:2.4 --replicas=3 --port=80 \
  --dry-run=client -o yaml > shop.yaml

vim shop.yaml
#   under spec.template.metadata.labels add one line below "app: shop":
#         tier: web

k -n base-kubectl-02 apply -f shop.yaml
k -n base-kubectl-02 rollout status deployment/shop
k -n base-kubectl-02 get pods -l app=shop,tier=web
```

The part of the file that matters after the edit:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: shop
  labels:
    app: shop
spec:
  replicas: 3
  selector:
    matchLabels:
      app: shop
  template:
    metadata:
      labels:
        app: shop
        tier: web
    spec:
      containers:
      - name: httpd
        image: httpd:2.4
        ports:
        - containerPort: 80
```

Why it works: `--dry-run=client` makes kubectl build the object without sending it and `-o yaml` prints it, so any create command doubles as a manifest generator. Flags cover the replica count and the port; the extra label has no flag, which is the normal case in the exam: generate what you can, edit the rest. The selector (`app: shop`) only has to be a subset of the Pod labels, so adding `tier: web` to the template does not break it. Passing `-n base-kubectl-02` to `apply` puts the Deployment in the right namespace whether or not the file has a `namespace:` line. Extra lines that kubectl generates, such as `resources: {}` and `status: {}`, are harmless.
