#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-14

fresh_ns $NS
kubectl -n $NS create deployment portal-web --image=nginx:1.27 >/dev/null
kubectl -n $NS create deployment portal-api --image=nginx:1.27 >/dev/null
kubectl -n $NS expose deployment portal-web --port=8080 --target-port=80 >/dev/null
kubectl -n $NS expose deployment portal-api --port=9000 --target-port=80 >/dev/null

# Two mistakes: path /api is Exact instead of Prefix, and path / uses the container port 80,
# which Service portal-web does not expose (it listens on 8080).
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: portal
spec:
  ingressClassName: traefik
  rules:
  - host: track.parcels.example.com
    http:
      paths:
      - path: /api
        pathType: Exact
        backend:
          service:
            name: portal-api
            port:
              number: 9000
      - path: /
        pathType: Prefix
        backend:
          service:
            name: portal-web
            port:
              number: 80
YAML

kubectl -n $NS rollout status deployment/portal-web --timeout=180s
kubectl -n $NS rollout status deployment/portal-api --timeout=180s
