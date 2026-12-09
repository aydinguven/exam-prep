#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-kustomize-02
DIR=/opt/ckad/dep-kustomize-02

fresh_ns $NS
# The manifests name no namespace. If they were applied without one in an earlier attempt, the
# objects are in whatever namespace was current then. They carry a label only this task uses.
kubectl delete deployments,services -A -l app.kubernetes.io/part-of=dep-kustomize-02 --ignore-not-found --wait=false >/dev/null 2>&1 || true

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

cat >"$DIR/deployment.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: ledger
  labels:
    app: ledger
    app.kubernetes.io/part-of: dep-kustomize-02
spec:
  replicas: 1
  selector:
    matchLabels:
      app: ledger
  template:
    metadata:
      labels:
        app: ledger
    spec:
      containers:
      - name: web
        image: nginx:1.27
        ports:
        - containerPort: 80
EOF

cat >"$DIR/service.yaml" <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: ledger
  labels:
    app: ledger
    app.kubernetes.io/part-of: dep-kustomize-02
spec:
  selector:
    app: ledger
  ports:
  - port: 80
    targetPort: 80
    protocol: TCP
EOF

chown -R "$LAB_USER": "$DIR"
