#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

on_node w1 "systemctl enable --now containerd; systemctl enable --now kubelet"
wait_for 150 bash -c '[ "$(kubectl get node w1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ]'
