#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-probes-03
DIR=/opt/ckad/obs-probes-03

fresh_ns $NS
wait_for 30 kubectl -n $NS get serviceaccount default || true

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# The application "starts" for 30 seconds. The liveness probe allows about 10.
cat >"$DIR/warehouse.yaml" <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: warehouse
  namespace: obs-probes-03
  labels:
    app: warehouse
spec:
  terminationGracePeriodSeconds: 2
  containers:
  - name: api
    image: busybox:1.36
    command: ["sh", "-c", "sleep 30; mkdir -p /www; echo ok > /www/ready; exec httpd -f -p 8080 -h /www"]
    ports:
    - containerPort: 8080
    livenessProbe:
      httpGet:
        path: /ready
        port: 8080
      periodSeconds: 5
      failureThreshold: 2
YAML
chown -R "$LAB_USER": "$DIR"
