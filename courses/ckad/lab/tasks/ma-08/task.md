---
id: ma-08
title: Send a share of the traffic to a canary
domain: deployment
competency: dep-strategies
host: cp1
minutes: 8
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Managing workloads, canary deployments
    url: https://kubernetes.io/docs/concepts/workloads/management/#canary-deployments
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
---

## Task

In namespace `ma-08`, Service `storefront` sends traffic to the 5 Pods of Deployment `storefront-stable`, which run `nginx:1.27`.

Test `nginx:1.28` as a canary that receives one fifth of the traffic:

1. Create a Deployment named `storefront-canary` with image `nginx:1.28`. Its selector and its Pod labels are `app=storefront` and `track=canary`.
2. The Service must balance over the Pods of both Deployments, with exactly 5 Pods behind it in total: `4` of `storefront-stable` and `1` of `storefront-canary`.

Do not change the Service, and do not change the image or the labels of `storefront-stable`.

## Hints

### Hint

Look at what the Service selects: `kubectl -n ma-08 describe service storefront`. Every ready Pod with those labels gets traffic, whichever Deployment it belongs to. The share of each version is its share of the Pods.

### Hint

Generate the canary with `kubectl create deployment storefront-canary --image=nginx:1.28 --dry-run=client -o yaml` and change the labels in three places: `spec.selector.matchLabels`, `spec.template.metadata.labels`, and the Deployment's own labels if you like.

### Hint

Canary with 1 replica, then `kubectl -n ma-08 scale deployment storefront-stable --replicas=4`. Check with `kubectl -n ma-08 get pods -l app=storefront -L track` and `kubectl -n ma-08 get endpointslices`.

## Checks

- Deployment storefront-canary runs image nginx:1.28
- storefront-canary selects and labels its Pods with app=storefront and track=canary
- Deployment storefront-canary has 1 ready replica
- Deployment storefront-stable has 4 ready replicas of nginx:1.27
- Service storefront has 5 endpoints, 4 stable Pods and 1 canary Pod

## Solution

```bash
k -n ma-08 describe service storefront        # Selector: app=storefront
k -n ma-08 get pods --show-labels             # app=storefront,track=stable
```

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: storefront-canary
  namespace: ma-08
  labels:
    app: storefront
    track: canary
spec:
  replicas: 1
  selector:
    matchLabels:
      app: storefront
      track: canary
  template:
    metadata:
      labels:
        app: storefront
        track: canary
    spec:
      containers:
      - name: nginx
        image: nginx:1.28
```

```bash
k apply -f canary.yaml
k -n ma-08 rollout status deployment/storefront-canary
k -n ma-08 scale deployment storefront-stable --replicas=4
k -n ma-08 get pods -l app=storefront -L track
k -n ma-08 get endpointslices
```

Why it works: the Service selects on `app=storefront` only, so it does not care which Deployment a Pod comes from. Both Deployments put that label on their Pods and tell them apart with `track`, which is also part of each Deployment's selector, so neither Deployment claims the other's Pods. A Service spreads connections evenly over its ready endpoints: with 4 stable Pods and 1 canary Pod, about one request in five reaches the new version. Moving the share is a matter of scaling the two Deployments.
