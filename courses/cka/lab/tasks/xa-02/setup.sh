#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

fresh_ns xa-02
cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: reporter
  namespace: xa-02
  labels:
    app: reporter
spec:
  replicas: 2
  selector:
    matchLabels:
      app: reporter
  template:
    metadata:
      labels:
        app: reporter
    spec:
      nodeSelector:
        kubernetes.io/hostname: w1
      terminationGracePeriodSeconds: 2
      containers:
        - name: reporter
          image: busybox:1.36
          command: ["sh", "-c", "echo reporter starting; sleeep 3600"]
EOF

# Wait until the first crash has happened so the symptom is visible.
wait_for 90 bash -c '[ "$(kubectl -n xa-02 get pods -l app=reporter -o jsonpath="{.items[0].status.containerStatuses[0].restartCount}")" -ge 1 ]'
