#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-gateway-04
RT=httproutes.gateway.networking.k8s.io

# eq <namespace> <kind> <name> <jsonpath> <expected>: the jsonpath output equals the expected text
EQ='[ "$(kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null)" = "$5" ]'

check "HTTPRoute to-https is attached to the listener http of Gateway web-gw" bash -c "$EQ" eq "$NS" "$RT" to-https '{.spec.parentRefs[*].name}/{.spec.parentRefs[*].sectionName}' web-gw/http
check "HTTPRoute to-https is for hostname web.example.test" bash -c "$EQ" eq "$NS" "$RT" to-https '{.spec.hostnames[*]}' web.example.test
check "A rule has a RequestRedirect filter to the scheme https with status code 301" bash -c "$EQ" eq "$NS" "$RT" to-https '{.spec.rules[*].filters[?(@.type=="RequestRedirect")].requestRedirect.scheme}/{.spec.rules[*].filters[?(@.type=="RequestRedirect")].requestRedirect.statusCode}' https/301
check "No rule of the route has a backend" bash -c "kubectl -n $NS get $RT to-https >/dev/null && [ -z \"\$(kubectl -n $NS get $RT to-https -o jsonpath='{.spec.rules[*].backendRefs[*].name}')\" ]"
