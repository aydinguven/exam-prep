#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

fresh_ns xa-08
kubectl delete persistentvolume xa-08-pv --ignore-not-found --timeout=60s >/dev/null 2>&1

on_node w1 "mkdir -p /opt/cka/xa-08 && echo 'xa-08 volume data' > /opt/cka/xa-08/index.html && chmod 755 /opt/cka/xa-08 && chmod 644 /opt/cka/xa-08/index.html"
