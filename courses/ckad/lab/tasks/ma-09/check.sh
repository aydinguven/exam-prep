#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-09
# probe <namespace> <pod name> <label> <url> <OPEN|BLOCKED>: a short-lived client Pod tries the URL.
# The Pod is deleted again whatever the outcome.
PROBE='probe() { kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=true --timeout=30s >/dev/null 2>&1; out="$(timeout 90 kubectl -n "$1" run "$2" --rm -i --restart=Never --quiet --image=busybox:1.36 --labels="$3" -- sh -c "sleep 2; for i in 1 2 3; do wget -qO- -T 3 $4 >/dev/null 2>&1 && echo OPEN && exit 0; sleep 1; done; echo BLOCKED" </dev/null 2>/dev/null)"; kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=false >/dev/null 2>&1; [ "$(echo "$out" | grep -xE "OPEN|BLOCKED" | tail -n 1)" = "$5" ]; }'

check "NetworkPolicy orders-api-ingress selects the Pods labelled app=orders-api" bash -c "[ \"\$(kubectl -n $NS get networkpolicy orders-api-ingress -o jsonpath='{.spec.podSelector.matchLabels.app}')\" = 'orders-api' ]"
check "A Pod labelled access=orders reaches orders-api on port 8080 and a Pod without that label does not" bash -c "$PROBE; probe $NS check-allowed access=orders http://orders-api:8080 OPEN && probe $NS check-other app=visitor http://orders-api:8080 BLOCKED"
check "A Pod labelled access=orders cannot reach orders-api on port 9090" bash -c "$PROBE; probe $NS check-admin access=orders http://orders-api:9090 BLOCKED"
