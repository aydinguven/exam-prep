#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-probes-02

fresh_ns $NS

# The application serves /healthz on port 8080. The readiness probe is right,
# the liveness probe asks port 8008, so the kubelet kills each container after
# about ten seconds. busybox as PID 1 ignores SIGTERM, hence the short grace period.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: inventory
  labels:
    app: inventory
spec:
  replicas: 2
  selector:
    matchLabels:
      app: inventory
  template:
    metadata:
      labels:
        app: inventory
    spec:
      terminationGracePeriodSeconds: 2
      containers:
      - name: api
        image: busybox:1.36
        command: ["sh", "-c", "mkdir -p /www && echo ok > /www/healthz && exec httpd -f -p 8080 -h /www"]
        ports:
        - containerPort: 8080
        readinessProbe:
          httpGet:
            path: /healthz
            port: 8080
          periodSeconds: 5
        livenessProbe:
          httpGet:
            path: /healthz
            port: 8008
          initialDelaySeconds: 5
          periodSeconds: 5
          failureThreshold: 2
YAML

# Broken on purpose: do not wait for readiness, only for the fault to show.
echo "Waiting for the first restart (up to 2 minutes) ..."
if ! wait_for 120 bash -c "kubectl -n $NS get pods -l app=inventory -o jsonpath='{.items[*].status.containerStatuses[*].restartCount}' | grep -q '[1-9]'"; then
  echo "WARNING: no container has been restarted yet. Look at: kubectl -n $NS get pods" >&2
fi
