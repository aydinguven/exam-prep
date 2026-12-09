#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-gateway-03
GW=gateways.gateway.networking.k8s.io
RT=httproutes.gateway.networking.k8s.io
LISTENERS='{range .spec.listeners[*]}{.protocol}{" "}{.port}{" "}{.hostname}{" "}{.tls.certificateRefs[*].name}{"\n"}{end}'
RULES='{range .spec.rules[*]}{.matches[0].path.type}{" "}{.matches[0].path.value}{" "}{.backendRefs[0].name}{":"}{.backendRefs[0].port}{"\n"}{end}'

# eq <namespace> <kind> <name> <jsonpath> <expected>: the jsonpath output equals the expected text
EQ='[ "$(kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null)" = "$5" ]'
# has <namespace> <kind> <name> <jsonpath> <line>: the jsonpath output contains exactly this line
HAS='kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null | grep -qxF -- "$5"'

check "Gateway store-gw uses gatewayClassName traefik" bash -c "$EQ" eq "$NS" "$GW" store-gw '{.spec.gatewayClassName}' traefik
check "Gateway store-gw has an HTTPS listener on port 443 for store.example.test with certificate Secret store-tls" bash -c "$HAS" has "$NS" "$GW" store-gw "$LISTENERS" 'HTTPS 443 store.example.test store-tls'
check "HTTPRoute store-route is attached to Gateway store-gw" bash -c "$EQ" eq "$NS" "$RT" store-route '{.spec.parentRefs[*].name}' store-gw
check "HTTPRoute store-route is for hostname store.example.test" bash -c "$EQ" eq "$NS" "$RT" store-route '{.spec.hostnames[*]}' store.example.test
check "Path prefix /api goes to Service api on port 8080" bash -c "$HAS" has "$NS" "$RT" store-route "$RULES" 'PathPrefix /api api:8080'
check "Path prefix / goes to Service front on port 80" bash -c "$HAS" has "$NS" "$RT" store-route "$RULES" 'PathPrefix / front:80'
check "Ingress store has been deleted" bash -c 'kubectl get namespace "$1" && [ -z "$(kubectl -n "$1" get ingress -o name)" ]' gone "$NS"
