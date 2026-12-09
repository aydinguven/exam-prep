#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for n in cp1 w1 w2; do
  kubectl taint node "$n" dedicated- >/dev/null 2>&1 || true
done
fresh_ns work-scheduling-02
