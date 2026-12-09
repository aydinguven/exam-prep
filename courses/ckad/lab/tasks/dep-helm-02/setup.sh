#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=dep-helm-02
DIR=/opt/ckad/dep-helm-02
CHART="$DIR/catalog"

# Deleting the namespace also deletes the release records (Secrets) of an earlier attempt.
fresh_ns $NS

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"
mkdir -p "$CHART/templates"

cat >"$CHART/Chart.yaml" <<'EOF'
apiVersion: v2
name: catalog
description: Product catalog service of the shop (CKAD lab chart)
type: application
version: 1.4.0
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
  name: {{ .Release.Name }}-catalog
  labels:
    app.kubernetes.io/name: catalog
    app.kubernetes.io/instance: {{ .Release.Name }}
spec:
  replicas: {{ .Values.replicaCount }}
  selector:
    matchLabels:
      app.kubernetes.io/name: catalog
      app.kubernetes.io/instance: {{ .Release.Name }}
  template:
    metadata:
      labels:
        app.kubernetes.io/name: catalog
        app.kubernetes.io/instance: {{ .Release.Name }}
    spec:
      containers:
      - name: app
        image: "{{ .Values.image.repository }}:{{ .Values.image.tag }}"
        ports:
        - containerPort: 80
          protocol: TCP
EOF

cat >"$CHART/templates/service.yaml" <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: {{ .Release.Name }}-catalog
  labels:
    app.kubernetes.io/name: catalog
    app.kubernetes.io/instance: {{ .Release.Name }}
spec:
  type: ClusterIP
  selector:
    app.kubernetes.io/name: catalog
    app.kubernetes.io/instance: {{ .Release.Name }}
  ports:
  - port: {{ .Values.service.port }}
    targetPort: 80
    protocol: TCP
EOF

chown -R "$LAB_USER": "$DIR"

# Revision 1: healthy, with two values that differ from the chart defaults.
helm -n $NS install shop "$CHART" --set replicaCount=3 --set service.port=8080 >/dev/null
kubectl -n $NS rollout status deployment/shop-catalog --timeout=180s

# Revision 2: an image tag that does not exist. Helm does not wait for Pods, so this returns at
# once and the rollout stays stuck on a new Pod that cannot pull its image. Do not wait for it.
helm -n $NS upgrade shop "$CHART" --reuse-values --set image.tag=1.82 >/dev/null
wait_for 30 bash -c "[ \"\$(kubectl -n $NS get rs -o name | wc -l)\" -ge 2 ]" || true
