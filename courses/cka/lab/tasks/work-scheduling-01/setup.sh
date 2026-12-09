#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

kubectl label nodes --all disktype- >/dev/null 2>&1 || true
fresh_ns work-scheduling-01
