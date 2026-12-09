#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/cka/xb-07
B=/root/cka-backup/xb-07

fresh_ns xb-07

rm -rf "$DIR"
mkdir -p "$DIR/base" "$DIR/overlays/prod"

cat >"$DIR/base/deployment.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: web
  labels:
    app: web
spec:
  replicas: 1
  selector:
    matchLabels:
      app: web
  template:
    metadata:
      labels:
        app: web
    spec:
      containers:
        - name: web
          image: nginx:1.27
          ports:
            - containerPort: 80
          envFrom:
            - configMapRef:
                name: web-config
EOF

cat >"$DIR/base/service.yaml" <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: web
  labels:
    app: web
spec:
  selector:
    app: web
  ports:
    - port: 80
      targetPort: 80
EOF

cat >"$DIR/base/kustomization.yaml" <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
  - deployment.yaml
  - service.yaml
EOF

cat >"$DIR/overlays/prod/kustomization.yaml" <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
  - ../../base
EOF

chown -R "$LAB_USER": "$DIR"

# Checksums of the base, so the check can tell that it was left alone.
mkdir -p "$B"
(cd "$DIR" && sha256sum base/deployment.yaml base/service.yaml base/kustomization.yaml >"$B/base.sha256")
