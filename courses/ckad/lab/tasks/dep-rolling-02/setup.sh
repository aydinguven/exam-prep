#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-rolling-02
REV="kubectl -n $NS get deploy catalog -o jsonpath='{.metadata.annotations.deployment\.kubernetes\.io/revision}'"
WAITING="kubectl -n $NS get pods -o jsonpath='{.items[*].status.containerStatuses[*].state.waiting.reason}'"

fresh_ns $NS

# Revision 1: healthy.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: catalog
  labels:
    app: catalog
  annotations:
    kubernetes.io/change-cause: "catalog on nginx 1.27"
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
kubectl -n $NS rollout status deployment/catalog --timeout=180s

# Revision 2: an image tag that does not exist. The rollout stalls on purpose, so it is not
# waited for: only until the revision exists and a new Pod shows the pull error.
kubectl -n $NS patch deployment catalog -p '{"metadata":{"annotations":{"kubernetes.io/change-cause":"catalog on nginx 1.28"}},"spec":{"template":{"spec":{"containers":[{"name":"web","image":"nginx:1.28.404"}]}}}}' >/dev/null
wait_for 30 bash -c "[ \"\$($REV)\" = '2' ]" || true
wait_for 60 bash -c "$WAITING | grep -Eq 'ErrImagePull|ImagePullBackOff'" || true
