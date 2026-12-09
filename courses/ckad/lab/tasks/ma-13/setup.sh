#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export PATH="$PATH:/usr/local/bin"
NS=ma-13
DIR=/opt/ckad/ma-13
CHART="$DIR/newsletter"

# Deleting the namespace also deletes the release records (Secrets) of an earlier attempt.
fresh_ns $NS

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"
mkdir -p "$CHART/templates"

cat >"$CHART/Chart.yaml" <<'EOF'
apiVersion: v2
name: newsletter
description: Newsletter sign-up page of the bookshop
type: application
version: 0.3.0
appVersion: "1.27"
EOF

cat >"$CHART/values.yaml" <<'EOF'
# Number of Pods
replicaCount: 1

image:
  repository: nginx
  # Image tag. Quote it in a values file, otherwise YAML reads it as a number.
  tag: "1.27"

service:
  # Port the Service listens on
  port: 80
EOF

cat >"$CHART/templates/deployment.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ .Release.Name }}-web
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
  name: {{ .Release.Name }}-web
  labels:
    app.kubernetes.io/name: {{ .Chart.Name }}
    app.kubernetes.io/instance: {{ .Release.Name }}
spec:
  type: ClusterIP
  selector:
    app.kubernetes.io/name: {{ .Chart.Name }}
    app.kubernetes.io/instance: {{ .Release.Name }}
  ports:
  - port: {{ .Values.service.port }}
    targetPort: 80
    protocol: TCP
EOF

chown -R "$LAB_USER": "$DIR"

# Revision 1, with one value that differs from the chart defaults.
if ! helm -n $NS install newsletter "$CHART" --set service.port=8080 >/dev/null; then
  echo "helm install failed." >&2
  exit 1
fi
kubectl -n $NS rollout status deployment/newsletter-web --timeout=180s
