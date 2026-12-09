#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-services-01

# eq <namespace> <kind> <name> <jsonpath> <expected>: the jsonpath output equals the expected text
EQ='[ "$(kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null)" = "$5" ]'
# eps <namespace> <service> <count>: the EndpointSlices of the Service list this many addresses
EPS='[ "$(kubectl -n "$1" get endpointslices -l kubernetes.io/service-name="$2" -o jsonpath="{.items[*].endpoints[*].addresses[*]}" 2>/dev/null | wc -w)" -eq "$3" ]'
# probe <namespace> <pod name> <label> <url> <OPEN|BLOCKED>: a short-lived client Pod tries the URL
PROBE='kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=true >/dev/null 2>&1; kubectl -n "$1" run "$2" --rm -i --restart=Never --image=busybox:1.36 --labels="$3" -- sh -c "sleep 2; for i in 1 2 3; do wget -qO- -T 3 $4 >/dev/null 2>&1 && echo OPEN && exit 0; sleep 1; done; echo BLOCKED" </dev/null 2>/dev/null | grep -x "$5"'

check "Service web-svc is of type ClusterIP" bash -c "$EQ" eq "$NS" service web-svc '{.spec.type}' ClusterIP
check "Service web-svc listens on port 8080 and forwards to targetPort 80" bash -c "$EQ" eq "$NS" service web-svc '{.spec.ports[*].port}:{.spec.ports[*].targetPort}' 8080:80
check "The EndpointSlice of web-svc lists both web Pods" bash -c "$EPS" eps "$NS" web-svc 2
check "A client Pod gets an answer from http://web-svc:8080" bash -c "$PROBE" probe "$NS" probe-svc role=probe http://web-svc:8080 OPEN
