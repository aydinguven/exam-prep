#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-ingress-01
PATHS='{range .spec.rules[*].http.paths[*]}{.path}{" "}{.pathType}{" "}{.backend.service.name}{":"}{.backend.service.port.number}{"\n"}{end}'

# eq <namespace> <kind> <name> <jsonpath> <expected>: the jsonpath output equals the expected text
EQ='[ "$(kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null)" = "$5" ]'
# has <namespace> <kind> <name> <jsonpath> <line>: the jsonpath output contains exactly this line
HAS='kubectl -n "$1" get "$2" "$3" -o jsonpath="$4" 2>/dev/null | grep -qxF -- "$5"'

check "Ingress site uses ingressClassName traefik" bash -c "$EQ" eq "$NS" ingress site '{.spec.ingressClassName}' traefik
check "Ingress site has one rule, for host site.example.test" bash -c "$EQ" eq "$NS" ingress site '{.spec.rules[*].host}' site.example.test
check "Path /shop with pathType Prefix goes to Service shop on port 80" bash -c "$HAS" has "$NS" ingress site "$PATHS" '/shop Prefix shop:80'
check "Path /blog with pathType Prefix goes to Service blog on port 8080" bash -c "$HAS" has "$NS" ingress site "$PATHS" '/blog Prefix blog:8080'
