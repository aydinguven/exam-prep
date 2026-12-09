#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=arch-helm-kustomize-02
DIR=/opt/cka/arch-helm-kustomize-02
CHART="$DIR/webapp"

# Deleting the namespace also deletes the release records (Secrets) of an earlier attempt.
fresh_ns "$NS"

rm -rf "$DIR"
mkdir -p "$CHART/templates"

cat >"$CHART/Chart.yaml" <<'EOF'
apiVersion: v2
name: webapp
description: A small nginx web application for the CKA lab
type: application
version: 0.1.0
appVersion: "1.27"
EOF

cat >"$CHART/values.yaml" <<'EOF'
# Number of Pods
replicaCount: 1

image:
  repository: nginx
  # Image tag. Quote it, otherwise YAML reads it as a number.
  tag: "1.27"

service:
  # ClusterIP or NodePort
  type: ClusterIP
  port: 80
EOF

cat >"$CHART/templates/deployment.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ .Release.Name }}-webapp
  labels:
    app.kubernetes.io/name: webapp
    app.kubernetes.io/instance: {{ .Release.Name }}
spec:
  replicas: {{ .Values.replicaCount }}
  selector:
    matchLabels:
      app.kubernetes.io/name: webapp
      app.kubernetes.io/instance: {{ .Release.Name }}
  template:
    metadata:
      labels:
        app.kubernetes.io/name: webapp
        app.kubernetes.io/instance: {{ .Release.Name }}
    spec:
      containers:
      - name: web
        image: "{{ .Values.image.repository }}:{{ .Values.image.tag }}"
        ports:
        - containerPort: 80
EOF

cat >"$CHART/templates/service.yaml" <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: {{ .Release.Name }}-webapp
  labels:
    app.kubernetes.io/name: webapp
    app.kubernetes.io/instance: {{ .Release.Name }}
spec:
  type: {{ .Values.service.type }}
  selector:
    app.kubernetes.io/name: webapp
    app.kubernetes.io/instance: {{ .Release.Name }}
  ports:
  - port: {{ .Values.service.port }}
    targetPort: 80
    protocol: TCP
EOF

chown -R "$LAB_USER": "$DIR"

if ! helm -n "$NS" install api "$CHART" --set replicaCount=2 >/dev/null; then
  echo "helm install failed." >&2
  exit 1
fi
kubectl -n "$NS" rollout status deployment/api-webapp --timeout=120s
