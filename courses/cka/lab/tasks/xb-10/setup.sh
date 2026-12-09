#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-10

kubectl label node w1 xb-10-disk- >/dev/null 2>&1 || true
fresh_ns $NS

cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: orders
  namespace: xb-10
  labels:
    app: orders
spec:
  replicas: 2
  selector:
    matchLabels:
      app: orders
  template:
    metadata:
      labels:
        app: orders
    spec:
      containers:
        - name: app
          image: busybox:1.36
          command: ["sh", "-c"]
          args:
            - |
              mkdir -p /var/log/app
              while true; do
                echo "$(date +%T) order processed" >> /var/log/app/orders.log
                sleep 2
              done
          volumeMounts:
            - name: logs
              mountPath: /var/log/app
      volumes:
        - name: logs
          emptyDir: {}
EOF

kubectl -n $NS rollout status deployment/orders --timeout=120s >/dev/null
