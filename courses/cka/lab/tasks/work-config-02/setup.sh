#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=work-config-02

fresh_ns $NS
kubectl -n $NS create configmap web-settings --from-literal=log_level=info --from-literal=mode=production >/dev/null
cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  namespace: work-config-02
  labels:
    app: web
spec:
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
      - name: nginx
        image: nginx:1.27
        env:
        - name: LOG_LEVEL
          valueFrom:
            configMapKeyRef:
              name: web-settings
              key: log_level
        - name: APP_MODE
          valueFrom:
            configMapKeyRef:
              name: web-settings
              key: app_mode
EOF
echo "Waiting for the Pods to get stuck (up to 90s) ..."
wait_for 90 bash -c 'kubectl -n work-config-02 get pods -o jsonpath="{.items[*].status.containerStatuses[*].state.waiting.reason}" | grep -q CreateContainerConfigError'
