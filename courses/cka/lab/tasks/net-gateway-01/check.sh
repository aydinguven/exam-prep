#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-gateway-01
GW=gateways.gateway.networking.k8s.io
RT=httproutes.gateway.networking.k8s.io
LISTENERS='{range .spec.listeners[*]}{.name}{" "}{.protocol}{" "}{.port}{"\n"}{end}'
RULES='{range .spec.rules[*]}{.matches[0].path.type}{" "}{.matches[0].path.value}{" "}{.backendRefs[0].name}{":"}{.backendRefs[0].port}{"\n"}{end}'

# eq <namespace> <kind> <name> <jsonpath> <expected>: the jsonpath output equals the expected text
EQ='[ "$(kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null)" = "$5" ]'
# has <namespace> <kind> <name> <jsonpath> <line>: the jsonpath output contains exactly this line
HAS='kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null | grep -qxF -- "$5"'

check "Gateway web-gw uses gatewayClassName traefik" bash -c "$EQ" eq "$NS" "$GW" web-gw '{.spec.gatewayClassName}' traefik
check "Gateway web-gw has a listener named http for protocol HTTP on port 80" bash -c "$HAS" has "$NS" "$GW" web-gw "$LISTENERS" 'http HTTP 80'
check "HTTPRoute web-route is attached to Gateway web-gw" bash -c "$EQ" eq "$NS" "$RT" web-route '{.spec.parentRefs[*].name}' web-gw
check "HTTPRoute web-route is for hostname web.example.test" bash -c "$EQ" eq "$NS" "$RT" web-route '{.spec.hostnames[*]}' web.example.test
check "Path prefix / goes to Service web on port 80" bash -c "$HAS" has "$NS" "$RT" web-route "$RULES" 'PathPrefix / web:80'
