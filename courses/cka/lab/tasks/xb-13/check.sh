#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-13
RUN="timeout 60 kubectl -n $NS run --rm -i --restart=Never --image=busybox:1.36"
DEL="kubectl -n $NS delete pod --ignore-not-found --timeout=20s"
REPORTS_OK="kubectl -n $NS exec deploy/reports -- wget -qO- -T 3 http://db"

check "Pods of Deployment reports reach Service db, also after the Pod is replaced" bash -c "kubectl -n $NS delete pod -l app=reports --grace-period=1 --timeout=40s; kubectl -n $NS rollout status deployment/reports --timeout=60s || exit 1; for i in 1 2 3 4 5 6; do $REPORTS_OK && exit 0; sleep 2; done; exit 1"
check "NetworkPolicy db-access still protects db: a Pod without permission stays blocked while reports gets through" bash -c "[ \"\$(kubectl -n $NS get networkpolicy db-access -o jsonpath='{.spec.podSelector.matchLabels.app}')\" = 'db' ] || exit 1; $REPORTS_OK || exit 1; $DEL xb13-probe-a; $RUN xb13-probe-a -- sh -c '! wget -qO- -T 3 http://db' </dev/null; rc=\$?; $DEL xb13-probe-a; exit \$rc"
check "Pods of Deployment frontend still reach Service db, as do the reports Pods" bash -c "$REPORTS_OK && kubectl -n $NS exec deploy/frontend -- wget -qO- -T 3 http://db"
