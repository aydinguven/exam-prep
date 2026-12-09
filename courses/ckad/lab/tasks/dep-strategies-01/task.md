---
id: dep-strategies-01
title: Blue/green cut-over with a Service selector
domain: deployment
competency: dep-strategies
host: cp1
minutes: 9
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
  - label: Service
    url: https://kubernetes.io/docs/concepts/services-networking/service/
  - label: Labels and selectors
    url: https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/
  - label: kubectl set selector
    url: https://kubernetes.io/docs/reference/kubectl/generated/kubectl_set/kubectl_set_selector/
---

## Task

In namespace `dep-strategies-01`, Deployment `blue` runs 3 replicas of `nginx:1.27`. Its Pods carry the labels `app=shop` and `version=v1`, and Service `shop` sends all traffic to them.

Release the next version with a blue/green deployment:

1. Create a Deployment named `green` in the same namespace with 3 replicas of image `nginx:1.28`. Its Pods must carry the labels `app=shop` and `version=v2`.
2. Wait until all 3 green Pods are ready.
3. Switch Service `shop` so that it sends traffic only to the green Pods.

Leave Deployment `blue` running with its 3 replicas, so that switching back stays possible. After the switch it must receive no traffic from the Service. Do not create a second Service.

## Hints

### Hint

`kubectl create deployment green --image=nginx:1.28 --replicas=3 --dry-run=client -o yaml > green.yaml` writes a manifest you can edit. It contains the label `app: green` in three places. The selector (`spec.selector.matchLabels`) and the Pod labels (`spec.template.metadata.labels`) must agree with each other and must be the labels the task asks for.

### Hint

A Service sends traffic to the Pods whose labels match `spec.selector`. Look at the current one with `kubectl -n dep-strategies-01 get service shop -o wide`. Nothing about the Pods has to change to move the traffic: only that selector.

### Hint

`kubectl set selector service shop 'app=shop,version=v2'` replaces the selector. Check the result with `kubectl get endpointslices -l kubernetes.io/service-name=shop` and compare the addresses with `kubectl get pods -o wide -L version`.

## Checks

- Deployment green has 3 ready replicas of image nginx:1.28
- The Pod template of green has the labels app=shop and version=v2
- The selector of Service shop has version=v2
- The EndpointSlices of Service shop list exactly the 3 green Pod IPs
- Deployment blue still has 3 ready replicas of nginx:1.27 and none of its Pods is an endpoint of Service shop

## Solution

```bash
k -n dep-strategies-01 get service shop -o wide          # SELECTOR app=shop,version=v1
k -n dep-strategies-01 get pods --show-labels

cat <<'EOF' | k -n dep-strategies-01 apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: green
spec:
  replicas: 3
  selector:
    matchLabels:
      app: shop
      version: v2
  template:
    metadata:
      labels:
        app: shop
        version: v2
    spec:
      containers:
      - name: web
        image: nginx:1.28
EOF

k -n dep-strategies-01 rollout status deployment/green

k -n dep-strategies-01 set selector service shop 'app=shop,version=v2'

k -n dep-strategies-01 get endpointslices -l kubernetes.io/service-name=shop
k -n dep-strategies-01 get pods -o wide -L version       # the slice lists only the v2 addresses
```

The manifest is the output of `kubectl create deployment green --image=nginx:1.28 --replicas=3 --dry-run=client -o yaml` with the labels changed. To switch back, run the same `set selector` command with `version=v1`.

Why it works: a Service does not know about Deployments. It sends traffic to every ready Pod whose labels match its selector. Blue and green Pods share `app=shop` and differ in `version`, so the selector `app=shop,version=v2` matches the green Pods only, and the EndpointSlice controller swaps the three blue addresses for the three green ones within a second or two. The green Deployment was fully ready before the switch, so no request hits a starting Pod. Blue is untouched and still running, which makes the rollback a single selector change. `kubectl patch service shop -p '{"spec":{"selector":{"version":"v2"}}}'` does the same switch by changing one key.
