#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-logs-02

fresh_ns $NS

kubectl -n $NS create configmap billing-config \
  --from-literal=db_host=db.internal --from-literal=db_port=5432 >/dev/null

# The app needs DB_HOST. The Deployment injects the value under the wrong
# variable name (DB_HOSTNAME), so the app runs for 25 seconds, logs a fatal
# error and exits. While the new instance is running, the error is only in the
# logs of the previous instance.
kubectl -n $NS apply -f - >/dev/null <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: billing
  labels:
    app: billing
spec:
  replicas: 1
  selector:
    matchLabels:
      app: billing
  template:
    metadata:
      labels:
        app: billing
    spec:
      terminationGracePeriodSeconds: 2
      containers:
      - name: app
        image: busybox:1.36
        command: ["sh", "-c"]
        args:
        - |
          echo "billing service starting"
          echo "loading configuration"
          sleep 25
          if [ -z "$DB_HOST" ]; then
            echo "FATAL: required environment variable DB_HOST is not set" >&2
            exit 1
          fi
          echo "connected to database at $DB_HOST"
          while true; do sleep 3600; done
        env:
        - name: DB_HOSTNAME
          valueFrom:
            configMapKeyRef:
              name: billing-config
              key: db_host
        - name: DB_PORT
          valueFrom:
            configMapKeyRef:
              name: billing-config
              key: db_port
EOF

echo "Waiting for the first crash (up to 2 minutes) ..."
if ! wait_for 120 bash -c "kubectl -n $NS get pods -l app=billing -o jsonpath='{.items[*].status.containerStatuses[*].restartCount}' | grep -q '[1-9]'"; then
  echo "WARNING: the billing container has not restarted yet. Look at: kubectl -n $NS get pods" >&2
fi
