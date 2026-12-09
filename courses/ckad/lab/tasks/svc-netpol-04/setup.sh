#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-netpol-04
DIR=/opt/ckad/svc-netpol-04

fresh_ns $NS

# Three correct policies. They select Pods by the label "role".
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny-ingress
spec:
  podSelector: {}
  policyTypes:
  - Ingress
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-web-to-backend
spec:
  podSelector:
    matchLabels:
      role: backend
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          role: web
    ports:
    - protocol: TCP
      port: 8080
---
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-backend-to-datastore
spec:
  podSelector:
    matchLabels:
      role: datastore
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          role: backend
    ports:
    - protocol: TCP
      port: 6379
YAML

# The fault: Deployment api carries role=backend on the Deployment object only. Its Pod template,
# and therefore its Pods, have no role label, so no allow policy matches them.
# frontend and api are busybox web servers, so wget and nc are available in them for testing.
# The short grace period makes replaced Pods disappear quickly (httpd as PID 1 ignores SIGTERM).
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: frontend
  labels:
    app: frontend
    role: web
spec:
  replicas: 1
  selector:
    matchLabels:
      app: frontend
  template:
    metadata:
      labels:
        app: frontend
        role: web
    spec:
      terminationGracePeriodSeconds: 2
      containers:
      - name: web
        image: busybox:1.36
        command: ["sh", "-c", "mkdir -p /www && echo frontend > /www/index.html && exec httpd -f -p 8080 -h /www"]
        ports:
        - containerPort: 8080
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  labels:
    app: api
    role: backend
spec:
  replicas: 2
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      terminationGracePeriodSeconds: 2
      containers:
      - name: api
        image: busybox:1.36
        command: ["sh", "-c", "mkdir -p /www && echo api > /www/index.html && exec httpd -f -p 8080 -h /www"]
        ports:
        - containerPort: 8080
---
apiVersion: v1
kind: Service
metadata:
  name: api
  labels:
    app: api
spec:
  selector:
    app: api
  ports:
  - port: 8080
    targetPort: 8080
    protocol: TCP
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: db
  labels:
    app: db
    role: datastore
spec:
  replicas: 1
  selector:
    matchLabels:
      app: db
  template:
    metadata:
      labels:
        app: db
        role: datastore
    spec:
      containers:
      - name: redis
        image: redis:7
        ports:
        - containerPort: 6379
---
apiVersion: v1
kind: Service
metadata:
  name: db
  labels:
    app: db
spec:
  selector:
    app: db
  ports:
  - port: 6379
    targetPort: 6379
    protocol: TCP
YAML

kubectl -n $NS rollout status deployment/frontend --timeout=180s
kubectl -n $NS rollout status deployment/api --timeout=180s
kubectl -n $NS rollout status deployment/db --timeout=180s

# Fingerprint of all NetworkPolicies in the namespace (name, uid and spec), kept in a root-owned
# directory so that the check can prove that none was added, changed, recreated or removed.
[ "$(kubectl -n $NS get networkpolicy -o name | wc -l)" -eq 3 ]
rm -rf "$DIR"
install -d -o root -g root -m 0755 "$DIR"
kubectl -n $NS get networkpolicy -o json | jq -cS '[.items[] | {name: .metadata.name, uid: .metadata.uid, spec: .spec}] | sort_by(.name)' | sha256sum | cut -d' ' -f1 >"$DIR/policies.sha256"
chmod 0600 "$DIR/policies.sha256"
[ -s "$DIR/policies.sha256" ]
