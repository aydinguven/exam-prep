#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-gateway-02
RT=httproutes.gateway.networking.k8s.io
BACKENDS='{range .spec.rules[*].backendRefs[*]}{.name}{":"}{.port}{" "}{.weight}{"\n"}{end}'
PERRULE='{range .spec.rules[*]}{.backendRefs[*].name}{"\n"}{end}'

# eq <namespace> <kind> <name> <jsonpath> <expected>: the jsonpath output equals the expected text
EQ='[ "$(kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null)" = "$5" ]'
# has <namespace> <kind> <name> <jsonpath> <line>: the jsonpath output contains exactly this line
HAS='kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null | grep -qxF -- "$5"'

check "HTTPRoute app-split is attached to Gateway app-gw" bash -c "$EQ" eq "$NS" "$RT" app-split '{.spec.parentRefs[*].name}' app-gw
check "HTTPRoute app-split is for hostname app.example.test" bash -c "$EQ" eq "$NS" "$RT" app-split '{.spec.hostnames[*]}' app.example.test
check "Backend app-v1 on port 80 has weight 80" bash -c "$HAS" has "$NS" "$RT" app-split "$BACKENDS" 'app-v1:80 80'
check "Backend app-v2 on port 80 has weight 20" bash -c "$HAS" has "$NS" "$RT" app-split "$BACKENDS" 'app-v2:80 20'
check "Both backends are in the same rule" bash -c 'kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null | grep -w app-v1 | grep -qw app-v2' rule "$NS" "$RT" app-split "$PERRULE"
