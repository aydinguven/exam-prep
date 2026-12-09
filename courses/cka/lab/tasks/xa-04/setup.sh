#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

fresh_ns xa-04
cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: portal
  namespace: xa-04
  labels:
    app: portal
spec:
  replicas: 4
  selector:
    matchLabels:
      app: portal
  template:
    metadata:
      labels:
        app: portal
    spec:
      nodeSelector:
        kubernetes.io/hostname: w1
      containers:
        - name: nginx
          image: nginx:1.27
          ports:
            - containerPort: 80
EOF
kubectl -n xa-04 rollout status deployment/portal --timeout=180s

# Revision 2: an image tag that does not exist, so the rollout hangs.
kubectl -n xa-04 set image deployment/portal nginx=nginx:1.27-broken >/dev/null
wait_for 60 bash -c '[ "$(kubectl -n xa-04 get deploy portal -o jsonpath="{.metadata.annotations.deployment\.kubernetes\.io/revision}")" = "2" ]'
