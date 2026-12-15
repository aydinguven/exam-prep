---
id: obs-deprecations
title: API deprecations
domain: observability
competency: obs-deprecations
order: 1
minutes: 22
---

## The idea

Every Kubernetes object belongs to an **API group** and is written in one **version** of that group. The first line of a manifest names both: `apiVersion: batch/v1` means group `batch`, version `v1`. Core objects such as Pods, Services and ConfigMaps have no group name, so they write only the version: `apiVersion: v1`.

A kind matures through versions:

| Level | Looks like | What it promises |
|---|---|---|
| Alpha | `v1alpha1` | Off by default, may change or disappear in any release without notice |
| Beta | `v1beta1`, `v2beta2` | Well tested, but fields may still change, and the version has a limited life |
| Stable | `v1`, `v2` | Stays available for the whole of Kubernetes 1.x |

The deprecation policy in two sentences: a stable version is never removed within a major version of Kubernetes. A beta version, once deprecated, is still served for at least 9 months or 3 minor releases, whichever is longer, and is then removed.

Removed means the API server no longer **serves** that version. The kind itself is still there under a newer version, and objects already stored in the cluster can be read through it. Only manifests that still name the old version break. That is the exam scenario: an old file, a refusal, and you repair the file.

## The error

```bash
kubectl apply -f old-cleanup.yaml
# error: resource mapping not found for name: "cleanup" ... no matches for kind "CronJob" in version "batch/v1beta1"
# ensure CRDs are installed first
```

Read it as: this cluster has no kind CronJob in version `batch/v1beta1`. The line about CRDs is a generic guess by `kubectl` and is wrong here.

A version that is deprecated but still served keeps working, with a warning that names the release that will remove it and the version to use instead. Fix the file while it is only a warning.

## Find the version the cluster serves

```bash
kubectl api-resources | grep -i cronjob       # NAME SHORTNAMES APIVERSION NAMESPACED KIND
# cronjobs   cj   batch/v1   true   CronJob
kubectl api-resources --api-group=networking.k8s.io
kubectl api-versions | grep -e batch -e policy     # every group/version the server offers
kubectl explain cronjob | head -n 3
# GROUP:      batch
# KIND:       CronJob
# VERSION:    v1
```

`kubectl api-resources` is the fastest: its APIVERSION column can be pasted into the file. `kubectl api-versions` lists group/version pairs, so you see at a glance that `policy/v1beta1` is gone. `kubectl explain` prints GROUP and VERSION, then the fields of that version.

## Repair a manifest by hand

1. Replace `apiVersion` with the served version.
2. Ask the API server to check the file without creating anything: `kubectl apply --dry-run=server -f file.yaml`. Only a server-side dry run runs every check a real apply would.
3. Fix the field it complains about, repeat step 2 until it is clean, then apply for real.

For CronJob, step 1 is the whole repair. Other kinds changed the shape of their fields when they became stable. `kubectl explain ingress.spec.rules.http.paths.backend --recursive` lists the current field names. Three changes you should know without looking:

**Deployment**, from `extensions/v1beta1` or `apps/v1beta2` to `apps/v1`: `spec.selector` is required. `extensions/v1beta1` filled it in from the template labels; `apps/v1` refuses a Deployment without one, and also one whose selector does not match the template labels.

**Ingress**, from `extensions/v1beta1` or `networking.k8s.io/v1beta1` to `networking.k8s.io/v1`:

| Old field | Field in `networking.k8s.io/v1` |
|---|---|
| `backend.serviceName: blog` | `backend.service.name: blog` |
| `backend.servicePort: 80` | `backend.service.port.number: 80` |
| `backend.servicePort: http` (a port name) | `backend.service.port.name: http` |
| `spec.backend` | `spec.defaultBackend` |
| no `pathType` | `pathType` required on every path: `Prefix`, `Exact` or `ImplementationSpecific` |

The repaired pair:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: blog
spec:
  replicas: 2
  selector:                 # required in apps/v1
    matchLabels:
      app: blog
  template:
    metadata:
      labels:
        app: blog           # must match the selector
    spec:
      containers:
      - name: blog
        image: nginx:1.28
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: blog
spec:
  ingressClassName: traefik
  rules:
  - host: blog.example.test
    http:
      paths:
      - path: /posts
        pathType: Prefix    # required in v1
        backend:
          service:
            name: blog      # was serviceName
            port:
              number: 80    # was servicePort
```

**HorizontalPodAutoscaler**, from `autoscaling/v2beta1` to `autoscaling/v2`: the target of a metric moved into a `target` block. The old one-line `targetAverageUtilization: 60` under `resource` becomes:

```yaml
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: blog
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: blog
  minReplicas: 2
  maxReplicas: 5
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:                    # was targetAverageUtilization: 60
        type: Utilization
        averageUtilization: 60
```

When the old file is short, generating a fresh object in the current version and copying the values over is often quicker than repairing:

```bash
kubectl create deployment blog --image=nginx:1.28 --replicas=2 --dry-run=client -o yaml
kubectl create ingress blog --class=traefik --rule="blog.example.test/posts*=blog:80" --dry-run=client -o yaml
kubectl create cronjob cleanup --image=busybox:1.36 --schedule="0 3 * * *" --dry-run=client -o yaml
```

In `--rule`, a path ending in `*` becomes `pathType: Prefix`, without it `Exact`.

## Removed versions that still turn up

| Kind | Old apiVersion | Not served since | Use |
|---|---|---|---|
| Deployment | `extensions/v1beta1`, `apps/v1beta1`, `apps/v1beta2` | v1.16 | `apps/v1` |
| DaemonSet | `extensions/v1beta1`, `apps/v1beta2` | v1.16 | `apps/v1` |
| ReplicaSet | `extensions/v1beta1`, `apps/v1beta1`, `apps/v1beta2` | v1.16 | `apps/v1` |
| StatefulSet | `apps/v1beta1`, `apps/v1beta2` | v1.16 | `apps/v1` |
| NetworkPolicy | `extensions/v1beta1` | v1.16 | `networking.k8s.io/v1` |
| Ingress | `extensions/v1beta1`, `networking.k8s.io/v1beta1` | v1.22 | `networking.k8s.io/v1` |
| CronJob | `batch/v1beta1` | v1.25 | `batch/v1` |
| PodDisruptionBudget | `policy/v1beta1` | v1.25 | `policy/v1` |
| HorizontalPodAutoscaler | `autoscaling/v2beta1` | v1.25 | `autoscaling/v2` |
| HorizontalPodAutoscaler | `autoscaling/v2beta2` | v1.26 | `autoscaling/v2` |

The complete list, release by release with the field changes of each kind, is the **Deprecated API Migration Guide** on kubernetes.io, under Reference, API Overview (`/docs/reference/using-api/deprecation-guide/`), or search the docs for "deprecation guide". It is allowed in the exam.

## kubectl convert

The migration guide mentions `kubectl convert -f old.yaml --output-version apps/v1`. It is a separate plugin, not part of `kubectl`. It is not installed in this lab and you cannot count on it in the exam, so learn the manual repair.

## Exam traps

- Believing "ensure CRDs are installed first". The kind exists; the version does not.
- Changing only the `apiVersion` of a Deployment or Ingress and moving on. Run `--dry-run=server` until it is silent.
- `apiVersion: v1` for a CronJob. A version without a group is the core group, which has no CronJob.
- `pathType: prefix`. Values are case-sensitive: `Prefix`, `Exact`, `ImplementationSpecific`.
- An answer file that asks for the `group/version` of a kind wants `policy/v1`, not `v1` and not `policy`.
- A PodDisruptionBudget with `selector: {}` selects no Pods in `policy/v1beta1` but every Pod of the namespace in `policy/v1`.

## Find it in the docs

- [Deprecated API Migration Guide](https://kubernetes.io/docs/reference/using-api/deprecation-guide/)
- [Kubernetes Deprecation Policy](https://kubernetes.io/docs/reference/using-api/deprecation-policy/)
- [API Overview: versioning](https://kubernetes.io/docs/reference/using-api/)
- [kubectl api-resources](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_api-resources/)
- [kubectl explain](https://kubernetes.io/docs/reference/kubectl/generated/kubectl_explain/)
- [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/)

## Try it

```bash
kubectl create namespace try-deprecations
cat > old-cleanup.yaml <<'EOF'
apiVersion: batch/v1beta1
kind: CronJob
metadata:
  name: cleanup
spec:
  schedule: "0 3 * * *"
  jobTemplate:
    spec:
      template:
        spec:
          restartPolicy: OnFailure
          containers:
          - name: cleanup
            image: busybox:1.36
            command: ["sh", "-c", "echo cleaning up"]
EOF
kubectl -n try-deprecations apply -f old-cleanup.yaml      # no matches for kind "CronJob" in version "batch/v1beta1"
kubectl api-resources | grep -i cronjob
sed -i 's#^apiVersion: batch/v1beta1#apiVersion: batch/v1#' old-cleanup.yaml
kubectl -n try-deprecations apply --dry-run=server -f old-cleanup.yaml
kubectl -n try-deprecations apply -f old-cleanup.yaml

kubectl api-versions | grep -e policy -e autoscaling       # only the served versions
kubectl explain ingress.spec.rules.http.paths --recursive | head -n 20
kubectl -n try-deprecations create ingress blog --class=traefik --rule="blog.example.test/posts*=blog:80" --dry-run=server -o yaml

kubectl delete namespace try-deprecations
rm old-cleanup.yaml
```

Then do the tasks for this topic.
