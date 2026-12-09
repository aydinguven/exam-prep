#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=base-kubectl-03
DIR=/opt/ckad/base-kubectl-03

fresh_ns $NS
rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# mkpod <name> <image> <node> <tier> <env>
# One Pod per call, two seconds apart, so that every Pod has its own creation second. The
# order is not alphabetical, which makes sorting by age differ from the default listing.
mkpod() {
  kubectl -n $NS apply -f - >/dev/null <<YAML
apiVersion: v1
kind: Pod
metadata:
  name: $1
  labels:
    app: $1
    tier: $4
    env: $5
spec:
  nodeSelector:
    kubernetes.io/hostname: $3
  containers:
  - name: main
    image: $2
YAML
  sleep 2
}

mkpod ledger redis:7 w1 data prod
mkpod search httpd:2.4 w2 api dev
mkpod cart nginx:1.27 w1 api prod
mkpod audit registry.k8s.io/pause:3.10 w2 data dev
mkpod mailer nginx:1.27 w2 api prod
mkpod billing nginx:1.28 w1 api prod

kubectl -n $NS wait --for=condition=Ready pod --all --timeout=240s
