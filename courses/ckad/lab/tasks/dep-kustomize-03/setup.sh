#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-kustomize-03
DIR=/opt/ckad/dep-kustomize-03

fresh_ns $NS
# The base names no namespace. If it was applied without one in an earlier attempt, its objects
# are in whatever namespace was current then. They carry a label only this task uses.
kubectl delete deployments,services -A -l app.kubernetes.io/part-of=dep-kustomize-03 --ignore-not-found --wait=false >/dev/null 2>&1 || true

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"
mkdir -p "$DIR/base" "$DIR/overlays/staging"

cat >"$DIR/base/deployment.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: reports
  labels:
    app: reports
spec:
  replicas: 1
  selector:
    matchLabels:
      app: reports
  template:
    metadata:
      labels:
        app: reports
    spec:
      containers:
      - name: app
        image: nginx:1.27
        ports:
        - containerPort: 80
EOF

cat >"$DIR/base/service.yaml" <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: reports
  labels:
    app: reports
spec:
  selector:
    app: reports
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
labels:
- pairs:
    app.kubernetes.io/part-of: dep-kustomize-03
EOF

# Input for the ConfigMap the user has to generate in the overlay.
cat >"$DIR/overlays/staging/settings.env" <<'EOF'
REPORT_FORMAT=pdf
CACHE_TTL=120
EOF

chown -R "$LAB_USER": "$DIR"
