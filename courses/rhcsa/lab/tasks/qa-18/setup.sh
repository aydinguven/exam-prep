#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Neither rule is present on w1 at the start.
bash "$LAB_DIR/tasks/qa-18/reset.sh"

on_node w1 "systemctl is-active --quiet firewalld" || { echo "firewalld is not running on w1. Run the node preparation again." >&2; exit 1; }
echo "Ready. This task is done on w1."
