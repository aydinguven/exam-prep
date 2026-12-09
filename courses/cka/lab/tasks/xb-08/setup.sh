#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-08

fresh_ns $NS

cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: web
  namespace: xb-08
spec:
  serviceName: web-headless
  replicas: 2
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
        - name: web
          image: nginx:1.27
          ports:
            - name: http
              containerPort: 80
EOF

rm -rf /opt/cka/xb-08
mkdir -p /opt/cka/xb-08
chown -R "$LAB_USER": /opt/cka/xb-08

kubectl -n $NS rollout status statefulset/web --timeout=180s >/dev/null
