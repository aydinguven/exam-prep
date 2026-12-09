#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-helm-01
DIR=/opt/ckad/dep-helm-01
CHART="$DIR/storefront"

# Deleting the namespace also deletes the release records (Secrets) of an earlier attempt.
fresh_ns $NS

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"
mkdir -p "$CHART/templates"

cat >"$CHART/Chart.yaml" <<'EOF'
apiVersion: v2
name: storefront
description: Web front end of the shop (CKAD lab chart)
type: application
version: 0.3.0
appVersion: "1.27"
EOF

cat >"$CHART/values.yaml" <<'EOF'
# Number of Pods
replicaCount: 1

image:
  repository: nginx
  # Image tag. Keep the quotes, otherwise YAML reads a tag such as 1.30 as a number.
  tag: "1.27"

service:
  # Port of the Service. The container always listens on 80.
  port: 80
EOF

cat >"$CHART/templates/deployment.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ .Release.Name }}-storefront
  labels:
    app.kubernetes.io/name: storefront
    app.kubernetes.io/instance: {{ .Release.Name }}
spec:
  replicas: {{ .Values.replicaCount }}
  selector:
    matchLabels:
      app.kubernetes.io/name: storefront
      app.kubernetes.io/instance: {{ .Release.Name }}
  template:
    metadata:
      labels:
        app.kubernetes.io/name: storefront
        app.kubernetes.io/instance: {{ .Release.Name }}
    spec:
      containers:
      - name: web
        image: "{{ .Values.image.repository }}:{{ .Values.image.tag }}"
        ports:
        - containerPort: 80
          protocol: TCP
EOF

cat >"$CHART/templates/service.yaml" <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: {{ .Release.Name }}-storefront
  labels:
    app.kubernetes.io/name: storefront
    app.kubernetes.io/instance: {{ .Release.Name }}
spec:
  type: ClusterIP
  selector:
    app.kubernetes.io/name: storefront
    app.kubernetes.io/instance: {{ .Release.Name }}
  ports:
  - port: {{ .Values.service.port }}
    targetPort: 80
    protocol: TCP
EOF

chown -R "$LAB_USER": "$DIR"
