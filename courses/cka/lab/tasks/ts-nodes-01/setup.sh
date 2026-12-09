#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

on_node w2 "systemctl disable --now kubelet"
echo "Waiting for w2 to go NotReady (up to 90s) ..."
wait_for 90 bash -c '[ "$(kubectl get node w2 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" != "True" ]'
