#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

CONF=/var/lib/kubelet/config.yaml
BAK=/root/cka-backup/xa-05

# Restore the original kubelet configuration if the backup is still there, then make sure the kubelet runs.
on_node w2 "if [ -f $BAK/config.yaml ]; then cp -p $BAK/config.yaml $CONF; fi; rm -rf $BAK; rm -f /etc/kubernetes/pki/ca-root.crt; systemctl enable kubelet >/dev/null 2>&1; systemctl restart kubelet"
kubectl uncordon w2 >/dev/null 2>&1
wait_for 120 bash -c '[ "$(kubectl get node w2 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]' \
  || echo "WARNING: w2 is not Ready yet, check the kubelet on w2"

kubectl delete namespace xa-05 --ignore-not-found --wait=false >/dev/null
