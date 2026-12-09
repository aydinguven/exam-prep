#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-services-03
W2IP="$(kubectl get node w2 -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}')"

# eq <namespace> <kind> <name> <jsonpath> <expected>: the jsonpath output equals the expected text
EQ='[ "$(kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null)" = "$5" ]'
# eps <namespace> <service> <count>: the EndpointSlices of the Service list this many addresses
EPS='[ "$(kubectl -n "$1" get endpointslices -l kubernetes.io/service-name="$2" -o jsonpath="{.items[*].endpoints[*].addresses[*]}" 2>/dev/null | wc -w)" -eq "$3" ]'
# probe <namespace> <pod name> <label> <url> <OPEN|BLOCKED>: a short-lived client Pod tries the URL
PROBE='kubectl -n "$1" delete pod "$2" --ignore-not-found --wait=true >/dev/null 2>&1; kubectl -n "$1" run "$2" --rm -i --restart=Never --image=busybox:1.36 --labels="$3" -- sh -c "sleep 2; for i in 1 2 3; do wget -qO- -T 3 $4 >/dev/null 2>&1 && echo OPEN && exit 0; sleep 1; done; echo BLOCKED" </dev/null 2>/dev/null | grep -x "$5"'

check "Service peers-hl is headless (clusterIP None) with port 80" bash -c "$EQ" eq "$NS" service peers-hl '{.spec.clusterIP}:{.spec.ports[*].port}' None:80
check "The EndpointSlice of peers-hl lists all three peers Pods" bash -c "$EPS" eps "$NS" peers-hl 3
check "A client Pod reaches a peers Pod through the name peers-hl" bash -c "$PROBE" probe "$NS" probe-hl role=probe http://peers-hl OPEN
check "Service front is of type NodePort with nodePort 31280" bash -c "$EQ" eq "$NS" service front '{.spec.type}:{.spec.ports[*].nodePort}' NodePort:31280
check "A client Pod gets an answer from node w2 on port 31280" bash -c "$PROBE" probe "$NS" probe-np role=probe "http://$W2IP:31280" OPEN
