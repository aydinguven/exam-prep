#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/ckad/base-yaml-01

fresh_ns base-yaml-01
rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# Four deliberate mistakes, each with one possible repair:
#   line 9   misspelled field: replica (must be replicas)
#   line 17  indentation: spec has 5 spaces (must be 4, in line with metadata)
#   line 22  a list written as a map: the dash in front of containerPort is missing
#   line 25  a number where a string is required: 300 must be "300"
# The file is not applied here: it cannot be.
cat >"$DIR/app.yaml" <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: notes
  namespace: base-yaml-01
  labels:
    app: notes
spec:
  replica: 2
  selector:
    matchLabels:
      app: notes
  template:
    metadata:
      labels:
        app: notes
     spec:
      containers:
      - name: web
        image: httpd:2.4
        ports:
          containerPort: 80
        env:
        - name: CACHE_TTL
          value: 300
YAML

chown -R "$LAB_USER": "$DIR"
