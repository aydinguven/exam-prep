---
id: dep-strategies-02
title: Send a fifth of the traffic to a canary
domain: deployment
competency: dep-strategies
host: cp1
minutes: 9
difficulty: 2
kind: build
snapshot: false
docs:
  - label: Canary deployments
    url: https://kubernetes.io/docs/concepts/workloads/management/#canary-deployments
  - label: Deployments
    url: https://kubernetes.io/docs/concepts/workloads/controllers/deployment/
  - label: Service
    url: https://kubernetes.io/docs/concepts/services-networking/service/
---

## Task

In namespace `dep-strategies-02`, Deployment `checkout-stable` runs 5 replicas of `nginx:1.27` behind Service `checkout`. The next version, `nginx:1.28`, must first be tried on a small share of the traffic.

1. Create a Deployment named `checkout-canary` with image `nginx:1.28`. Its Pods must carry the labels `app=checkout` and `track=canary`.
2. Service `checkout` must send traffic to the Pods of both Deployments. Do not change the Service.
3. The Service must end up with exactly 5 Pods behind it, 20 percent of them canary: 4 stable Pods and 1 canary Pod.

Do not change the image or the labels of `checkout-stable`.

## Hints

### Hint

Look at what the Service selects: `kubectl -n dep-strategies-02 get service checkout -o wide`. Then look at the labels of the stable Pods with `kubectl get pods --show-labels`. The Service uses only one of the two labels, so any Pod with that label gets traffic, whichever Deployment owns it.

### Hint

Generate the canary with `kubectl create deployment checkout-canary --image=nginx:1.28 --replicas=1 --dry-run=client -o yaml` and change the labels in the selector and in the Pod template to `app: checkout` and `track: canary`. The `track` label keeps the two Deployments apart: each one manages only its own Pods.

### Hint

One canary Pod next to five stable Pods is 6 Pods and about 17 percent. To get 5 Pods and 20 percent, lower the stable Deployment: `kubectl scale deployment checkout-stable --replicas=4`.

## Checks

- Deployment checkout-canary has 1 ready replica of image nginx:1.28
- Deployment checkout-stable has 4 ready replicas of image nginx:1.27
- 1 running Pod has the labels app=checkout and track=canary, 4 have app=checkout and track=stable
- Service checkout has exactly 5 endpoints: 4 stable Pods and 1 canary Pod

## Solution

```bash
k -n dep-strategies-02 get service checkout -o wide      # SELECTOR app=checkout
k -n dep-strategies-02 get pods --show-labels            # app=checkout,track=stable

cat <<'EOF' | k -n dep-strategies-02 apply -f -
apiVersion: apps/v1
kind: Deployment
metadata:
  name: checkout-canary
spec:
  replicas: 1
  selector:
    matchLabels:
      app: checkout
      track: canary
  template:
    metadata:
      labels:
        app: checkout
        track: canary
    spec:
      containers:
      - name: web
        image: nginx:1.28
EOF

k -n dep-strategies-02 rollout status deployment/checkout-canary
k -n dep-strategies-02 scale deployment checkout-stable --replicas=4

k -n dep-strategies-02 get pods -L track
k -n dep-strategies-02 get endpointslices -l kubernetes.io/service-name=checkout
```

Why it works: the Service selects `app=checkout` only, so it picks up the Pods of both Deployments. Each Deployment selects on `app` and `track` together, so neither touches the other's Pods and each can be scaled on its own. The Service spreads new connections evenly over its ready endpoints, so with 4 stable and 1 canary endpoint about one connection in five reaches the new version. The share is set by the replica ratio and is only approximate: it holds over many connections, not for every five requests. Starting the canary before scaling the stable Deployment down keeps at least 5 Pods serving the whole time. To abort, scale the canary to 0 and the stable Deployment back to 5.
