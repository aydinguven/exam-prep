#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

on_node w1 "systemctl disable --now containerd"
echo "Waiting for w1 to go NotReady (up to 150s) ..."
wait_for 150 bash -c '[ "$(kubectl get node w1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" != "True" ]'
