#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-17

fresh_ns $NS

cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  namespace: xb-17
  labels:
    app: api
spec:
  replicas: 2
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      containers:
        - name: api
          image: ngnix:1.27
          ports:
            - containerPort: 80
          readinessProbe:
            httpGet:
              path: /
              port: 8080
            periodSeconds: 5
            failureThreshold: 2
---
apiVersion: v1
kind: Service
metadata:
  name: api
  namespace: xb-17
spec:
  selector:
    app: api
  ports:
    - port: 80
      targetPort: 80
EOF

# The rollout cannot finish; just wait until the Pods exist and show the pull error.
wait_for 90 bash -c 'kubectl -n xb-17 get pods -l app=api -o jsonpath="{.items[*].status.containerStatuses[*].state.waiting.reason}" | grep -Eq "ErrImagePull|ImagePullBackOff"'
