#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

fresh_ns work-scheduling-04
kubectl label nodes --all work-scheduling-04-zone- >/dev/null 2>&1 || true
kubectl label node w1 work-scheduling-04-zone=east --overwrite >/dev/null
kubectl label node w2 work-scheduling-04-zone=north --overwrite >/dev/null
