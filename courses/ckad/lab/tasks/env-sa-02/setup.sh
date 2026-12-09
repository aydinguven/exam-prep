#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-sa-02
DIR=/opt/ckad/env-sa-02

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

fresh_ns $NS

# Three ServiceAccounts with neutral names. Only svc-blue may list Pods:
#   svc-amber -> role-a (get pods only), svc-blue -> role-b (get, list, watch pods), svc-green -> role-c (configmaps)
for sa in svc-amber svc-blue svc-green; do
  kubectl -n $NS create serviceaccount "$sa" >/dev/null
done
kubectl -n $NS create role role-a --verb=get --resource=pods >/dev/null
kubectl -n $NS create role role-b --verb=get,list,watch --resource=pods >/dev/null
kubectl -n $NS create role role-c --verb=get,list,watch --resource=configmaps >/dev/null
kubectl -n $NS create rolebinding bind-1 --role=role-a --serviceaccount=$NS:svc-amber >/dev/null
kubectl -n $NS create rolebinding bind-2 --role=role-c --serviceaccount=$NS:svc-green >/dev/null
kubectl -n $NS create rolebinding bind-3 --role=role-b --serviceaccount=$NS:svc-blue >/dev/null

# The workload still runs under the default ServiceAccount.
kubectl -n $NS apply -f - >/dev/null <<'YAML'
apiVersion: apps/v1
kind: Deployment
metadata:
  name: watcher
  labels:
    app: watcher
spec:
  replicas: 2
  selector:
    matchLabels:
      app: watcher
  template:
    metadata:
      labels:
        app: watcher
    spec:
      terminationGracePeriodSeconds: 5
      containers:
      - name: watcher
        image: busybox:1.36
        command: ["sleep", "86400"]
YAML

kubectl -n $NS rollout status deployment/watcher --timeout=180s
