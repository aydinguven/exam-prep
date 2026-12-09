#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Deleting the namespace also removes an earlier release (Helm keeps its records in Secrets there).
fresh_ns xa-10

CHART=/opt/cka/xa-10/webapp
rm -rf /opt/cka/xa-10
mkdir -p "$CHART/templates"

cat >"$CHART/Chart.yaml" <<'EOF'
apiVersion: v2
name: webapp
description: A small web application
type: application
version: 0.1.0
appVersion: "1.27"
EOF

cat >"$CHART/values.yaml" <<'EOF'
# Number of Pods
replicaCount: 1

image:
  repository: nginx
  tag: "1.27"

service:
  port: 80

# Node labels the Pods require
nodeSelector:
  kubernetes.io/hostname: w1
EOF

cat >"$CHART/templates/deployment.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ .Release.Name }}-{{ .Chart.Name }}
  labels:
    app.kubernetes.io/name: {{ .Chart.Name }}
    app.kubernetes.io/instance: {{ .Release.Name }}
spec:
  replicas: {{ .Values.replicaCount }}
  selector:
    matchLabels:
      app.kubernetes.io/name: {{ .Chart.Name }}
      app.kubernetes.io/instance: {{ .Release.Name }}
  template:
    metadata:
      labels:
        app.kubernetes.io/name: {{ .Chart.Name }}
        app.kubernetes.io/instance: {{ .Release.Name }}
    spec:
      {{- with .Values.nodeSelector }}
      nodeSelector:
        {{- toYaml . | nindent 8 }}
      {{- end }}
      containers:
        - name: web
          image: "{{ .Values.image.repository }}:{{ .Values.image.tag }}"
          ports:
            - name: http
              containerPort: 80
EOF

cat >"$CHART/templates/service.yaml" <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: {{ .Release.Name }}-{{ .Chart.Name }}
  labels:
    app.kubernetes.io/name: {{ .Chart.Name }}
    app.kubernetes.io/instance: {{ .Release.Name }}
spec:
  type: ClusterIP
  selector:
    app.kubernetes.io/name: {{ .Chart.Name }}
    app.kubernetes.io/instance: {{ .Release.Name }}
  ports:
    - name: http
      port: {{ .Values.service.port }}
      targetPort: http
EOF

chown -R "$LAB_USER": /opt/cka/xa-10
