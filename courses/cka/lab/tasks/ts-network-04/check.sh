#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-network-04
# Short-lived Pod without the frontend label: exits 0 only if it ran and its request was NOT answered. Always cleaned up.
BLOCKED="kubectl -n $NS delete pod check-stranger --ignore-not-found --wait=true --timeout=30s; timeout 60 kubectl -n $NS run check-stranger --rm -i --restart=Never --quiet --image=busybox:1.36 --labels=role=stranger -- sh -c 'if wget -q -O /dev/null -T 4 http://backend; then exit 1; else exit 0; fi' </dev/null; rc=\$?; kubectl -n $NS delete pod check-stranger --ignore-not-found --wait=false; exit \$rc"

check "Pod frontend, still labelled role=frontend, gets an answer from http://backend" wait_for 20 bash -c "[ \"\$(kubectl -n $NS get pod frontend -o jsonpath='{.metadata.labels.role}')\" = 'frontend' ] && kubectl -n $NS exec frontend -- wget -q -O /dev/null -T 3 http://backend"
check "NetworkPolicy backend-allow still protects the app=backend Pods and frontend is let in" wait_for 20 bash -c "[ \"\$(kubectl -n $NS get networkpolicy backend-allow -o jsonpath='{.spec.podSelector.matchLabels.app}')\" = 'backend' ] && [ \"\$(kubectl -n $NS get pods -l app=backend --field-selector=status.phase=Running --no-headers | wc -l)\" -eq 2 ] && kubectl -n $NS exec frontend -- wget -q -O /dev/null -T 3 http://backend"
check "A Pod without the frontend label is still blocked while frontend is let in" bash -c "kubectl -n $NS exec frontend -- wget -q -O /dev/null -T 3 http://backend && { $BLOCKED; }"
