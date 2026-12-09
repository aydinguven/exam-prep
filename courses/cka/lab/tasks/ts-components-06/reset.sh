#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-components-06

on_node w1 "rm -f /etc/kubernetes/manifests/guard.yaml"
wait_for 90 bash -c "! kubectl -n $NS get pod guard-w1"
kubectl delete namespace "$NS" --ignore-not-found --wait=false >/dev/null
