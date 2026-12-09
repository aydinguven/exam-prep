#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/cka/f-yaml-01

fresh_ns f-yaml-01
rm -rf "$DIR"
mkdir -p "$DIR"

# Three deliberate mistakes: apiVersion (line 1), indentation of image (line 20), unquoted env value (line 23).
cat >"$DIR/app.yaml" <<'EOF'
apiVersion: v1
kind: Deployment
metadata:
  name: app
  namespace: f-yaml-01
  labels:
    app: app
spec:
  replicas: 2
  selector:
    matchLabels:
      app: app
  template:
    metadata:
      labels:
        app: app
    spec:
      containers:
      - name: web
         image: nginx:1.27
        env:
        - name: APP_PORT
          value: 8080
EOF

chown -R "$LAB_USER": "$DIR"
