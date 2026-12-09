#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-pods-01
OUT=/opt/cka/net-pods-01

fresh_ns "$NS"

TOKEN="net-pods-01-$(date +%s)-$RANDOM"
kubectl -n "$NS" create configmap web-files \
  --from-literal=index.html="$TOKEN" \
  --from-literal=default.conf='server { listen 8081; location / { root /usr/share/nginx/html; index index.html; } }' >/dev/null

kubectl -n "$NS" apply -f - >/dev/null <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: web
  labels:
    app: web
spec:
  containers:
  - name: nginx
    image: nginx:1.27
    ports:
    - containerPort: 8080
    volumeMounts:
    - name: conf
      mountPath: /etc/nginx/conf.d
    - name: html
      mountPath: /usr/share/nginx/html
  volumes:
  - name: conf
    configMap:
      name: web-files
      items:
      - key: default.conf
        path: default.conf
  - name: html
    configMap:
      name: web-files
      items:
      - key: index.html
        path: index.html
EOF

kubectl -n "$NS" wait --for=condition=Ready pod/web --timeout=120s >/dev/null

mkdir -p "$OUT"
rm -f "$OUT/web-ip.txt" "$OUT/node.txt" "$OUT/port.txt" "$OUT/response.txt"
chown -R "$LAB_USER" "$OUT"
