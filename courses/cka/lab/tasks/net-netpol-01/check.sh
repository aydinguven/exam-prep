#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-netpol-01

# eq <namespace> <kind> <name> <jsonpath> <expected>: the jsonpath output equals the expected text
EQ='[ "$(kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null)" = "$5" ]'
# probe <namespace> <pod name> <label> <url> <OPEN|BLOCKED>: a short-lived client Pod tries the URL
PROBE='kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=true >/dev/null 2>&1; kubectl -n "$1" run "$2" --rm -i --restart=Never --image=busybox:1.36 --labels="$3" -- sh -c "sleep 2; for i in 1 2 3; do wget -qO- -T 3 $4 >/dev/null 2>&1 && echo OPEN && exit 0; sleep 1; done; echo BLOCKED" </dev/null 2>/dev/null | grep -x "$5"'

check "NetworkPolicy default-deny-ingress exists and isolates Pods for ingress" bash -c "$EQ" eq "$NS" networkpolicy default-deny-ingress '{.spec.policyTypes[*]}' Ingress
check "NetworkPolicy allow-frontend applies to the Pods labelled app=web" bash -c "$EQ" eq "$NS" networkpolicy allow-frontend '{.spec.podSelector.matchLabels.app}' web
check "A Pod labelled app=frontend reaches web on port 80" bash -c "$PROBE" probe "$NS" probe-frontend app=frontend http://web OPEN
check "A Pod labelled app=batch cannot reach web" bash -c "$PROBE" probe "$NS" probe-batch app=batch http://web BLOCKED
check "A Pod labelled app=frontend cannot reach api" bash -c "$PROBE" probe "$NS" probe-api app=frontend http://api BLOCKED
