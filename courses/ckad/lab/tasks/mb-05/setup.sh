#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=mb-05
DIR=/opt/ckad/mb-05

fresh_ns $NS

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# The application the PodDisruptionBudget in the manifest is written for.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: invoice-api
  labels:
    app: invoice-api
spec:
  replicas: 2
  selector:
    matchLabels:
      app: invoice-api
  template:
    metadata:
      labels:
        app: invoice-api
    spec:
      containers:
      - name: api
        image: nginx:1.27
        ports:
        - containerPort: 80
YAML

# Both API versions below stopped being served in v1.25.
cat >"$DIR/invoice-jobs.yaml" <<'YAML'
apiVersion: batch/v1beta1
kind: CronJob
metadata:
  name: invoice-export
spec:
  schedule: "15 4 1 * *"
  concurrencyPolicy: Forbid
  jobTemplate:
    spec:
      template:
        spec:
          restartPolicy: OnFailure
          containers:
          - name: export
            image: busybox:1.36
            command: ["sh", "-c", "echo exporting invoices"]
---
apiVersion: policy/v1beta1
kind: PodDisruptionBudget
metadata:
  name: invoice-api
spec:
  minAvailable: 1
  selector:
    matchLabels:
      app: invoice-api
YAML
chown -R "$LAB_USER": "$DIR"

kubectl -n $NS rollout status deployment/invoice-api --timeout=180s
