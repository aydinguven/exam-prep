#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-ingress-03

fresh_ns $NS
kubectl -n $NS create deployment checkout --image=nginx:1.27 --replicas=2 >/dev/null
kubectl -n $NS expose deployment checkout --name=checkout-svc --port=8080 --target-port=80 >/dev/null

# The backend names Service "checkout". The Service is called "checkout-svc".
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: checkout
spec:
  ingressClassName: traefik
  rules:
  - host: pay.example.com
    http:
      paths:
      - path: /checkout
        pathType: Prefix
        backend:
          service:
            name: checkout
            port:
              number: 8080
YAML

kubectl -n $NS rollout status deployment/checkout --timeout=180s
