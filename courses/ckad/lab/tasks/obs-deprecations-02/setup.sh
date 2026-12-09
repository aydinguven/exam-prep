#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-deprecations-02
DIR=/opt/ckad/obs-deprecations-02

fresh_ns $NS
rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# The Service is current and is created here. The manifest below is NOT applied:
# both of its apiVersions are no longer served and both objects need more than a new first line.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Service
metadata:
  name: catalog
  labels:
    app: catalog
spec:
  selector:
    app: catalog
  ports:
  - port: 8080
    targetPort: 80
    protocol: TCP
YAML

cat >"$DIR/shop.yaml" <<'YAML'
apiVersion: extensions/v1beta1
kind: Deployment
metadata:
  name: catalog
  labels:
    app: catalog
spec:
  replicas: 2
  template:
    metadata:
      labels:
        app: catalog
    spec:
      containers:
      - name: web
        image: nginx:1.27
        ports:
        - containerPort: 80
---
apiVersion: networking.k8s.io/v1beta1
kind: Ingress
metadata:
  name: catalog
spec:
  ingressClassName: traefik
  rules:
  - host: catalog.example.test
    http:
      paths:
      - path: /items
        backend:
          serviceName: catalog
          servicePort: 8080
YAML
chown -R "$LAB_USER": "$DIR"
