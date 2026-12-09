#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-rolling-03
DIR=/opt/ckad/dep-rolling-03

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

fresh_ns $NS

# Three revisions. Each one changes the Pod template and the change-cause in a single request,
# and is rolled out completely before the next, so the revisions are always numbered 1, 2, 3.

# Revision 1: nginx:1.27, LOG_LEVEL=warn
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: billing
  labels:
    app: billing
  annotations:
    kubernetes.io/change-cause: "release 1.0: stable baseline"
spec:
  replicas: 3
  selector:
    matchLabels:
      app: billing
  template:
    metadata:
      labels:
        app: billing
    spec:
      containers:
      - name: app
        image: nginx:1.27
        env:
        - name: LOG_LEVEL
          value: warn
        ports:
        - containerPort: 80
YAML
kubectl -n $NS rollout status deployment/billing --timeout=180s

# Revision 2: nginx:1.28, LOG_LEVEL=warn
kubectl -n $NS patch deployment billing -p '{"metadata":{"annotations":{"kubernetes.io/change-cause":"release 1.1: move to nginx 1.28"}},"spec":{"template":{"spec":{"containers":[{"name":"app","image":"nginx:1.28"}]}}}}' >/dev/null
kubectl -n $NS rollout status deployment/billing --timeout=180s

# Revision 3: nginx:1.28, LOG_LEVEL=debug
kubectl -n $NS patch deployment billing -p '{"metadata":{"annotations":{"kubernetes.io/change-cause":"release 1.2: debug logging"}},"spec":{"template":{"spec":{"containers":[{"name":"app","env":[{"name":"LOG_LEVEL","value":"debug"}]}]}}}}' >/dev/null
kubectl -n $NS rollout status deployment/billing --timeout=180s
