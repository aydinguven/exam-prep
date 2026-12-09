#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=arch-helm-kustomize-03
DIR=/opt/cka/arch-helm-kustomize-03
B=/root/cka-backup/arch-helm-kustomize-03

fresh_ns "$NS"

rm -rf "$DIR"
mkdir -p "$DIR/base" "$DIR/overlays"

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
      - name: nginx
        image: nginx:1.27
        ports:
        - containerPort: 80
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
    protocol: TCP
EOF

cat >"$DIR/base/kustomization.yaml" <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- deployment.yaml
- service.yaml
EOF

chown -R "$LAB_USER": "$DIR"

# Checksums of the base, so check.sh can tell whether it was edited.
mkdir -p "$B"
(cd "$DIR/base" && sha256sum deployment.yaml service.yaml kustomization.yaml) >"$B/base.sha256"
