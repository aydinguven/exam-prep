#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-helm-03
DIR=/opt/ckad/dep-helm-03
CHART="$DIR/notifier"

# Deleting the namespace also deletes the release records (Secrets) of an earlier attempt.
fresh_ns $NS

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"
mkdir -p "$CHART/templates"

cat >"$CHART/Chart.yaml" <<'EOF'
apiVersion: v2
name: notifier
description: Sends notifications from one queue (CKAD lab chart)
type: application
version: 2.1.0
appVersion: "1.27"
EOF

cat >"$CHART/values.yaml" <<'EOF'
# Number of Pods
replicaCount: 1

image:
  repository: nginx
  # Image tag. Keep the quotes, otherwise YAML reads a tag such as 1.30 as a number.
  tag: "1.27"

# Name of the queue this notifier reads from
queue: default

# Log level of the notifier: info or debug
logLevel: info
EOF

cat >"$CHART/templates/configmap.yaml" <<'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: {{ .Release.Name }}-notifier
  labels:
    app.kubernetes.io/name: notifier
    app.kubernetes.io/instance: {{ .Release.Name }}
data:
  QUEUE: {{ .Values.queue | quote }}
  LOG_LEVEL: {{ .Values.logLevel | quote }}
EOF

cat >"$CHART/templates/deployment.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ .Release.Name }}-notifier
  labels:
    app.kubernetes.io/name: notifier
    app.kubernetes.io/instance: {{ .Release.Name }}
spec:
  replicas: {{ .Values.replicaCount }}
  selector:
    matchLabels:
      app.kubernetes.io/name: notifier
      app.kubernetes.io/instance: {{ .Release.Name }}
  template:
    metadata:
      labels:
        app.kubernetes.io/name: notifier
        app.kubernetes.io/instance: {{ .Release.Name }}
    spec:
      containers:
      - name: notifier
        image: "{{ .Values.image.repository }}:{{ .Values.image.tag }}"
        envFrom:
        - configMapRef:
            name: {{ .Release.Name }}-notifier
        ports:
        - containerPort: 80
          protocol: TCP
EOF

cat >"$CHART/templates/service.yaml" <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: {{ .Release.Name }}-notifier
  labels:
    app.kubernetes.io/name: notifier
    app.kubernetes.io/instance: {{ .Release.Name }}
spec:
  type: ClusterIP
  selector:
    app.kubernetes.io/name: notifier
    app.kubernetes.io/instance: {{ .Release.Name }}
  ports:
  - port: 80
    targetPort: 80
    protocol: TCP
EOF

chown -R "$LAB_USER": "$DIR"

# Three releases of the same chart. Only sms sets logLevel.
helm -n $NS install mail "$CHART" --set queue=mail --set replicaCount=2 >/dev/null
helm -n $NS install sms "$CHART" --set queue=sms --set logLevel=debug >/dev/null
helm -n $NS install push "$CHART" --set queue=push --set image.tag=1.28 >/dev/null

for r in mail sms push; do
  kubectl -n $NS rollout status deployment/$r-notifier --timeout=180s
done
