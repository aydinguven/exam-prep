#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-ingress-02
RULE='{.spec.rules[*].host} {.spec.rules[*].http.paths[*].path} {.spec.rules[*].http.paths[*].pathType} {.spec.rules[*].http.paths[*].backend.service.name}:{.spec.rules[*].http.paths[*].backend.service.port.number}'

# eq <namespace> <kind> <name> <jsonpath> <expected>: the jsonpath output equals the expected text
EQ='[ "$(kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null)" = "$5" ]'

check "Ingress shop has one TLS entry that uses Secret shop-tls" bash -c "$EQ" eq "$NS" ingress shop '{.spec.tls[*].secretName}' shop-tls
check "The TLS entry covers host shop.example.test" bash -c "$EQ" eq "$NS" ingress shop '{.spec.tls[*].hosts[*]}' shop.example.test
check "The rule for shop.example.test still sends / to Service shop on port 80" bash -c "$EQ" eq "$NS" ingress shop "$RULE" 'shop.example.test / Prefix shop:80'
check "Ingress shop still uses ingressClassName traefik" bash -c "$EQ" eq "$NS" ingress shop '{.spec.ingressClassName}' traefik
