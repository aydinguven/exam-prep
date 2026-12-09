#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-12

fresh_ns $NS
kubectl -n $NS create deployment shop --image=nginx:1.27 >/dev/null
kubectl -n $NS expose deployment shop --port=80 >/dev/null
kubectl -n $NS create deployment api --image=httpd:2.4 >/dev/null
kubectl -n $NS expose deployment api --port=8080 --target-port=80 >/dev/null

cat <<'EOF' | kubectl apply -f - >/dev/null
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: web
  namespace: xb-12
spec:
  ingressClassName: traefik
  rules:
    - host: shop.xb-12.example
      http:
        paths:
          - path: /api
            pathType: Prefix
            backend:
              service:
                name: api
                port:
                  number: 8080
          - path: /
            pathType: Prefix
            backend:
              service:
                name: shop
                port:
                  number: 80
EOF

kubectl -n $NS rollout status deployment/shop --timeout=120s >/dev/null
kubectl -n $NS rollout status deployment/api --timeout=120s >/dev/null
