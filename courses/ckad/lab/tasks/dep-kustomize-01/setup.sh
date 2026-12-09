#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-kustomize-01
DIR=/opt/ckad/dep-kustomize-01

fresh_ns $NS
# The base names no namespace. If it was applied by mistake in an earlier attempt, its objects
# are in whatever namespace was current then. They carry a label only this task uses.
kubectl delete deployments,services,configmaps -A -l app.kubernetes.io/part-of=dep-kustomize-01 --ignore-not-found --wait=false >/dev/null 2>&1 || true

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"
mkdir -p "$DIR/base" "$DIR/overlays/dev" "$DIR/overlays/prod"

cat >"$DIR/base/deployment.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: api
  labels:
    app: api
spec:
  replicas: 1
  selector:
    matchLabels:
      app: api
  template:
    metadata:
      labels:
        app: api
    spec:
      containers:
      - name: api
        image: nginx:1.27
        envFrom:
        - configMapRef:
            name: api-settings
        ports:
        - containerPort: 80
EOF

cat >"$DIR/base/service.yaml" <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: api
  labels:
    app: api
spec:
  selector:
    app: api
  ports:
  - port: 80
    targetPort: 80
    protocol: TCP
EOF

cat >"$DIR/base/configmap.yaml" <<'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: api-settings
  labels:
    app: api
data:
  LOG_LEVEL: info
  PAGE_SIZE: "20"
EOF

cat >"$DIR/base/kustomization.yaml" <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- deployment.yaml
- service.yaml
- configmap.yaml
labels:
- pairs:
    app.kubernetes.io/part-of: dep-kustomize-01
EOF

cat >"$DIR/overlays/dev/kustomization.yaml" <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- ../../base
namespace: dep-kustomize-01
namePrefix: dev-
labels:
- pairs:
    env: dev
  includeSelectors: true
EOF

cat >"$DIR/overlays/prod/kustomization.yaml" <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- ../../base
namespace: dep-kustomize-01
namePrefix: prod-
labels:
- pairs:
    env: prod
  includeSelectors: true
images:
- name: nginx
  newTag: "1.28"
replicas:
- name: api
  count: 3
EOF

chown -R "$LAB_USER": "$DIR"
