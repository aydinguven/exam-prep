#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-workloads-04

fresh_ns $NS

# A Pod without a controller. The short grace period makes its deletion quick.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: v1
kind: Pod
metadata:
  name: thumbnailer
  labels:
    app: thumbnailer
    tier: media
spec:
  terminationGracePeriodSeconds: 5
  containers:
  - name: nginx
    image: nginx:1.27
    env:
    - name: QUALITY
      value: "85"
    ports:
    - containerPort: 80
YAML

kubectl -n $NS wait --for=condition=Ready pod/thumbnailer --timeout=180s
