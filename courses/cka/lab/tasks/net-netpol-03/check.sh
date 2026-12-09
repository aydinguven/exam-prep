#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-netpol-03
REPORTS="http://$(kubectl -n "$NS" get service reports -o jsonpath='{.spec.clusterIP}')"

# eq <namespace> <kind> <name> <jsonpath> <expected>: the jsonpath output equals the expected text
EQ='[ "$(kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null)" = "$5" ]'
# probe <namespace> <pod name> <label> <url> <OPEN|BLOCKED>: a short-lived client Pod tries the URL
PROBE='kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=true >/dev/null 2>&1; kubectl -n "$1" run "$2" --rm -i --restart=Never --image=busybox:1.36 --labels="$3" -- sh -c "sleep 2; for i in 1 2 3; do wget -qO- -T 3 $4 >/dev/null 2>&1 && echo OPEN && exit 0; sleep 1; done; echo BLOCKED" </dev/null 2>/dev/null | grep -x "$5"'

check "NetworkPolicy client-egress selects app=client and has only the policy type Egress" bash -c "$EQ" eq "$NS" networkpolicy client-egress '{.spec.podSelector.matchLabels.app}:{.spec.policyTypes[*]}' client:Egress
check "A Pod labelled app=client resolves the name api and reaches it on port 80" bash -c "$PROBE" probe "$NS" probe-client-api app=client http://api.net-netpol-03.svc.cluster.local OPEN
check "A Pod labelled app=client cannot reach reports" bash -c "$PROBE" probe "$NS" probe-client-reports app=client "$REPORTS" BLOCKED
check "A Pod without that label still reaches reports" bash -c "$PROBE" probe "$NS" probe-other app=other "$REPORTS" OPEN
