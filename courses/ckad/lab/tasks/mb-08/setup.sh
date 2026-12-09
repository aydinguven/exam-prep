#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-08
DIR=/opt/ckad/mb-08

fresh_ns $NS
# The base names no namespace. If it was applied on its own in an earlier attempt, its objects
# are in whatever namespace was current then. They carry a label only this task uses.
kubectl delete deployments,services -A -l app.kubernetes.io/part-of=mb-08 --ignore-not-found --wait=false >/dev/null 2>&1 || true

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"
mkdir -p "$DIR/base"

cat >"$DIR/base/deployment.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: parcel-api
  labels:
    app: parcel-api
spec:
  replicas: 1
  selector:
    matchLabels:
      app: parcel-api
  template:
    metadata:
      labels:
        app: parcel-api
    spec:
      containers:
      - name: api
        image: nginx:1.27
        ports:
        - containerPort: 80
EOF

cat >"$DIR/base/service.yaml" <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: parcel-api
  labels:
    app: parcel-api
spec:
  selector:
    app: parcel-api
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
    app.kubernetes.io/part-of: mb-08
EOF

chown -R "$LAB_USER": "$DIR"
