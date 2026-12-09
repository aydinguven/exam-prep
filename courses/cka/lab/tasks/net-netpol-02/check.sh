#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-netpol-02
API=http://api.net-netpol-02.svc.cluster.local

# eq <namespace> <kind> <name> <jsonpath> <expected>: the jsonpath output equals the expected text
EQ='[ "$(kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null)" = "$5" ]'
# probe <namespace> <pod name> <label> <url> <OPEN|BLOCKED>: a short-lived client Pod tries the URL
PROBE='kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=true >/dev/null 2>&1; kubectl -n "$1" run "$2" --rm -i --restart=Never --image=busybox:1.36 --labels="$3" -- sh -c "sleep 2; for i in 1 2 3; do wget -qO- -T 3 $4 >/dev/null 2>&1 && echo OPEN && exit 0; sleep 1; done; echo BLOCKED" </dev/null 2>/dev/null | grep -x "$5"'

check "NetworkPolicy api-from-trusted applies to the Pods labelled app=api" bash -c "$EQ" eq "$NS" networkpolicy api-from-trusted '{.spec.podSelector.matchLabels.app}' api
check "A Pod in namespace net-netpol-02-trusted reaches api on port 80" bash -c "$PROBE" probe "$NS-trusted" probe-trusted-80 role=probe "$API:80" OPEN
check "A Pod in namespace net-netpol-02-trusted cannot reach api on port 8080" bash -c "$PROBE" probe "$NS-trusted" probe-trusted-8080 role=probe "$API:8080" BLOCKED
check "A Pod in namespace net-netpol-02-guest cannot reach api on port 80" bash -c "$PROBE" probe "$NS-guest" probe-guest role=probe "$API:80" BLOCKED
check "A Pod in namespace net-netpol-02 itself cannot reach api on port 80" bash -c "$PROBE" probe "$NS" probe-same role=probe "$API:80" BLOCKED
