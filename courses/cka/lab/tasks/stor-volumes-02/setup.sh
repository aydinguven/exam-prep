#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# No namespaced work in this task. Start from a clean state.
kubectl delete pv stor-volumes-02-pv --ignore-not-found --timeout=60s >/dev/null 2>&1 || true
for n in cp1 w1 w2; do
  on_node "$n" "rm -rf /srv/cka/stor-volumes-02" || true
done
