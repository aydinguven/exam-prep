#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-deploy-02

fresh_ns $NS
cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: work-deploy-02
  labels:
    app: api
spec:
  replicas: 4
  strategy:
    type: Recreate
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
EOF
kubectl -n $NS rollout status deployment/api --timeout=120s
kubectl -n $NS rollout pause deployment/api >/dev/null
