#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-quotas-02

fresh_ns $NS
wait_for 30 kubectl -n $NS get serviceaccount default || true

# The budget of the namespace. It names requests.cpu, requests.memory and limits.memory,
# so every Pod must set all three.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: ResourceQuota
metadata:
  name: compute-budget
spec:
  hard:
    pods: "6"
    requests.cpu: 500m
    requests.memory: 256Mi
    limits.memory: 512Mi
YAML

# Wait until the quota controller has filled in the status, so the quota is in force.
wait_for 30 bash -c "[ -n \"\$(kubectl -n $NS get resourcequota compute-budget -o jsonpath='{.status.hard.pods}')\" ]" || true

# The Deployment sets no resources at all, so the ReplicaSet cannot create a single Pod:
# "failed quota: compute-budget: must specify limits.memory, requests.cpu, requests.memory".
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: catalog
  labels:
    app: catalog
spec:
  replicas: 4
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
YAML

# Broken on purpose: do not wait for a rollout. Wait for the symptom instead.
if ! wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deploy catalog -o jsonpath='{.status.conditions[?(@.type==\"ReplicaFailure\")].status}')\" = 'True' ]"; then
  echo "WARNING: Deployment catalog does not report ReplicaFailure yet. Look at: kubectl -n $NS describe rs" >&2
fi
