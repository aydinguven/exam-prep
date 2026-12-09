#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-authz-03
DIR=/opt/ckad/env-authz-03

fresh_ns $NS
kubectl label namespace $NS pod-security.kubernetes.io/enforce=restricted --overwrite >/dev/null

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# Rejected by the restricted level: it asks for root and sets none of the required fields.
cat >"$DIR/pod.yaml" <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: ticker
  namespace: env-authz-03
  labels:
    app: ticker
spec:
  securityContext:
    runAsUser: 0
  containers:
  - name: ticker
    image: busybox:1.36
    command: ["sleep", "3600"]
YAML
chown -R "$LAB_USER": "$DIR"
