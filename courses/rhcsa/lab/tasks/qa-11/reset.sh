#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

rm -rf /opt/rhcsa/qa-11
on_node w1 "rm -rf /opt/rhcsa/qa-11" >/dev/null 2>&1 || true
exit 0
