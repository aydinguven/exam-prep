---
id: obs-deprecations-02
title: Bring a Deployment and an Ingress up to current API versions
domain: observability
competency: obs-deprecations
host: cp1
minutes: 10
difficulty: 2
kind: troubleshoot
snapshot: false
docs:
  - label: Deprecated API Migration Guide
    url: https://kubernetes.io/docs/reference/using-api/deprecation-guide/
  - label: Ingress
    url: https://kubernetes.io/docs/concepts/services-networking/ingress/
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
  - label: kubectl explain
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_explain/
---

## Task

The file `/opt/ckad/obs-deprecations-02/shop.yaml` on `cp1` holds two objects taken from an old cluster: a Deployment `catalog` and an Ingress `catalog`. This cluster accepts neither. The Service `catalog` they belong to already exists in namespace `obs-deprecations-02`.

1. Repair both objects in the file so that they use API versions this cluster serves, and apply the file in namespace `obs-deprecations-02`. Changing the `apiVersion` lines is not enough for either object.
2. Keep what the objects describe: the Deployment runs 2 replicas of container `web` with image `nginx:1.27` and Pod label `app: catalog`. The Ingress has class `traefik`, host `catalog.example.test` and sends path `/items` to Service `catalog` on port `8080`. Give that path the `pathType` `Prefix`.
3. Write the `apiVersion` that a PodDisruptionBudget manifest must use on this cluster to `/opt/ckad/obs-deprecations-02/pdb-version.txt`. The file contains only that value, in the form `group/version`, on one line.

`kubectl convert` is not installed. Do not change the Service.

## Hints

### Hint

`kubectl api-resources | grep -i -e deployment -e ingress -e disruption` lists the served `apiVersion` of all three kinds at once. Fix the two `apiVersion` lines first, then let the API server tell you what else is wrong: `kubectl -n obs-deprecations-02 apply --dry-run=server -f shop.yaml`.

### Hint

A Deployment in `apps/v1` must say which Pods it owns: `spec.selector.matchLabels`, with the same labels as `spec.template.metadata.labels`. The old API filled this in by itself, the current one does not.

### Hint

The backend of an Ingress path changed shape. `kubectl explain ingress.spec.rules.http.paths --recursive` prints the current fields: `pathType`, and under `backend` a `service` with `name` and `port.number`. The old `serviceName` and `servicePort` no longer exist.

## Checks

- Deployment catalog has 2 of 2 replicas ready with image nginx:1.27
- Service catalog has the 2 Pods of the Deployment behind it
- Ingress catalog has class traefik and host catalog.example.test
- Ingress catalog routes path /items with pathType Prefix
- The backend of that path is Service catalog on port number 8080
- File /opt/ckad/obs-deprecations-02/pdb-version.txt holds the group/version of PodDisruptionBudget

## Solution

```bash
cd /opt/ckad/obs-deprecations-02
k api-resources | grep -i -e deployment -e ingress -e disruption
# deployments ... apps/v1, ingresses ... networking.k8s.io/v1, poddisruptionbudgets ... policy/v1
vim shop.yaml
```

The repaired file:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: catalog
  labels:
    app: catalog
spec:
  replicas: 2
  selector:
    matchLabels:
      app: catalog
  template:
    metadata:
      labels:
        app: catalog
    spec:
      containers:
      - name: web
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: catalog
spec:
  ingressClassName: traefik
  rules:
  - host: catalog.example.test
    http:
      paths:
      - path: /items
        pathType: Prefix
        backend:
          service:
            name: catalog
            port:
              number: 8080
```

```bash
k -n obs-deprecations-02 apply --dry-run=server -f shop.yaml     # no errors left
k -n obs-deprecations-02 apply -f shop.yaml
k -n obs-deprecations-02 rollout status deployment/catalog
k -n obs-deprecations-02 describe ingress catalog

echo policy/v1 > pdb-version.txt
```

Why it works: `extensions/v1beta1` Deployments were removed in v1.16 and `networking.k8s.io/v1beta1` Ingresses in v1.22, so the API server could not match either object to anything it serves. The stable versions are stricter than the old ones. `apps/v1` no longer derives the selector from the template labels, so `spec.selector` is required. In `networking.k8s.io/v1` the backend fields `serviceName` and `servicePort` became `service.name` and `service.port.number`, and every path needs a `pathType`. A server-side dry run sends the file through the real validation without creating anything, which makes it the quickest way to find the next error. PodDisruptionBudget went from `policy/v1beta1` to `policy/v1`, and `kubectl api-resources` or `kubectl explain pdb` shows that without any documentation.
