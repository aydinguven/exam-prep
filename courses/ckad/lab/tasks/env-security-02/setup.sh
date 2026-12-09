#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-security-02

fresh_ns $NS

# A small web server that writes to exactly two places when it starts: /var/www and /tmp.
# With a read-only root filesystem and no volumes there, the start command fails and the
# container restarts, so the Pod never becomes Ready.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: storefront
  labels:
    app: storefront
spec:
  replicas: 2
  selector:
    matchLabels:
      app: storefront
  template:
    metadata:
      labels:
        app: storefront
    spec:
      terminationGracePeriodSeconds: 5
      containers:
      - name: web
        image: busybox:1.36
        command: ["sh", "-c"]
        args:
        - |
          [ -d /var/www ] || mkdir -p /var/www
          echo "storefront ok" > /var/www/index.html && date > /tmp/started && exec httpd -f -p 80 -h /var/www
        ports:
        - containerPort: 80
        readinessProbe:
          httpGet:
            path: /
            port: 80
          periodSeconds: 3
YAML

kubectl -n $NS rollout status deployment/storefront --timeout=180s
