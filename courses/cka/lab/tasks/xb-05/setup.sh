#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-05

fresh_ns $NS
kubectl -n $NS create secret generic app-secret --from-literal=DB_USER=report --from-literal=DB_PASSWORD=pa55w0rd >/dev/null

cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: report
  namespace: xb-05
  labels:
    app: report
spec:
  replicas: 1
  selector:
    matchLabels:
      app: report
  template:
    metadata:
      labels:
        app: report
    spec:
      containers:
        - name: web
          image: nginx:1.27
        - name: worker
          image: busybox:1.36
          command: ["sh", "-c"]
          args:
            - |
              i=0
              while true; do
                i=$((i + 1))
                echo "worker: processed batch $i"
                if [ $((i % 4)) -eq 0 ]; then
                  echo "worker: ERROR code=WX-4471 upstream timeout on batch $i"
                fi
                sleep 3
              done
          env:
            - name: DB_USER
              valueFrom:
                secretKeyRef:
                  name: app-secret
                  key: DB_USER
        - name: exporter
          image: busybox:1.36
          command: ["sh", "-c", "echo 'exporter: token loaded'; sleep 3600"]
          env:
            - name: API_TOKEN
              valueFrom:
                secretKeyRef:
                  name: app-secret
                  key: API_TOKEN
EOF

rm -rf /opt/cka/xb-05
mkdir -p /opt/cka/xb-05
chown -R "$LAB_USER": /opt/cka/xb-05

wait_for 120 bash -c '[ "$(kubectl -n xb-05 get pods -l app=report -o jsonpath="{.items[0].status.containerStatuses[?(@.name==\"worker\")].ready}")" = "true" ]'
