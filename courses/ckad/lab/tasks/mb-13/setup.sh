#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-13
DIR=/opt/ckad/mb-13
CHART="$DIR/tracker"

# Deleting the namespace also deletes the release records (Secrets) of an earlier attempt.
fresh_ns $NS

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"
mkdir -p "$CHART/templates"

cat >"$CHART/Chart.yaml" <<'EOF'
apiVersion: v2
name: tracker
description: Parcel tracking service for one region (CKAD lab chart)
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

# Region this tracker serves
region: central
EOF

cat >"$CHART/templates/configmap.yaml" <<'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: {{ .Release.Name }}-tracker
  labels:
    app.kubernetes.io/name: tracker
    app.kubernetes.io/instance: {{ .Release.Name }}
data:
  REGION: {{ .Values.region | quote }}
EOF

cat >"$CHART/templates/deployment.yaml" <<'EOF'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: {{ .Release.Name }}-tracker
  labels:
    app.kubernetes.io/name: tracker
    app.kubernetes.io/instance: {{ .Release.Name }}
spec:
  replicas: {{ .Values.replicaCount }}
  selector:
    matchLabels:
      app.kubernetes.io/name: tracker
      app.kubernetes.io/instance: {{ .Release.Name }}
  template:
    metadata:
      labels:
        app.kubernetes.io/name: tracker
        app.kubernetes.io/instance: {{ .Release.Name }}
    spec:
      containers:
      - name: tracker
        image: "{{ .Values.image.repository }}:{{ .Values.image.tag }}"
        envFrom:
        - configMapRef:
            name: {{ .Release.Name }}-tracker
        ports:
        - containerPort: 80
          protocol: TCP
EOF

cat >"$CHART/templates/service.yaml" <<'EOF'
apiVersion: v1
kind: Service
metadata:
  name: {{ .Release.Name }}-tracker
  labels:
    app.kubernetes.io/name: tracker
    app.kubernetes.io/instance: {{ .Release.Name }}
spec:
  type: ClusterIP
  selector:
    app.kubernetes.io/name: tracker
    app.kubernetes.io/instance: {{ .Release.Name }}
  ports:
  - port: 80
    targetPort: 80
    protocol: TCP
EOF

chown -R "$LAB_USER": "$DIR"

# north revision 1 (nginx 1.27) and revision 2 (nginx 1.28): both healthy.
helm -n $NS install north "$CHART" --set region=north --set replicaCount=2 >/dev/null
kubectl -n $NS rollout status deployment/north-tracker --timeout=180s
helm -n $NS upgrade north "$CHART" --set region=north --set replicaCount=2 --set image.tag=1.28 >/dev/null
kubectl -n $NS rollout status deployment/north-tracker --timeout=180s

# south: one healthy revision. The user uninstalls it.
helm -n $NS install south "$CHART" --set region=south >/dev/null
kubectl -n $NS rollout status deployment/south-tracker --timeout=180s

# north revision 3: an image tag that does not exist. Helm does not wait for Pods, so this
# returns at once and the rollout stays stuck on a new Pod that cannot pull its image.
# Do not wait for it to become ready, only for the new ReplicaSet to appear.
helm -n $NS upgrade north "$CHART" --set region=north --set replicaCount=2 --set image.tag=12.8 >/dev/null
wait_for 30 bash -c "[ \"\$(kubectl -n $NS get rs -l app.kubernetes.io/instance=north -o name | wc -l)\" -ge 3 ]" || true
