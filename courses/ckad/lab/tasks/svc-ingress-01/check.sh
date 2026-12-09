#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-ingress-01
# The path entry is selected by host and path, not by position.
P='.spec.rules[?(@.host=="shop.example.com")].http.paths[?(@.path=="/")]'

check "Ingress shop uses the IngressClass traefik" bash -c "[ \"\$(kubectl -n $NS get ingress shop -o jsonpath='{.spec.ingressClassName}')\" = 'traefik' ]"
check "Ingress shop has one host, shop.example.com, and one path, /" bash -c "[ \"\$(kubectl -n $NS get ingress shop -o jsonpath='{.spec.rules[*].host} {.spec.rules[*].http.paths[*].path}')\" = 'shop.example.com /' ]"
check "Path / of host shop.example.com has path type Prefix" bash -c "[ \"\$(kubectl -n $NS get ingress shop -o jsonpath='{$P.pathType}')\" = 'Prefix' ]"
check "Path / of host shop.example.com goes to Service shop-web on port 8080" bash -c "[ \"\$(kubectl -n $NS get ingress shop -o jsonpath='{$P.backend.service.name}:{$P.backend.service.port.number}')\" = 'shop-web:8080' ]"
