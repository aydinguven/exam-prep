#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ma-14
# Paths are selected by host and path value, not by position. Two rule entries for the same
# host (one per path) are accepted as well as one entry with two paths.
ROOT='.spec.rules[?(@.host=="books.example.com")].http.paths[?(@.path=="/")]'
SEARCH='.spec.rules[?(@.host=="books.example.com")].http.paths[?(@.path=="/api/search")]'

check "Ingress bookshop uses the IngressClass traefik" bash -c "[ \"\$(kubectl -n $NS get ingress bookshop -o jsonpath='{.spec.ingressClassName}')\" = 'traefik' ]"
check "Ingress bookshop has only the host books.example.com and exactly the paths / and /api/search" bash -c "[ \"\$(kubectl -n $NS get ingress bookshop -o jsonpath='{.spec.rules[*].host}' | tr ' ' '\n' | sort -u | xargs)|\$(kubectl -n $NS get ingress bookshop -o jsonpath='{.spec.rules[*].http.paths[*].path}' | tr ' ' '\n' | sort | xargs)\" = 'books.example.com|/ /api/search' ]"
check "Path / has path type Prefix and goes to Service storefront on port 80" bash -c "[ \"\$(kubectl -n $NS get ingress bookshop -o jsonpath='{$ROOT.pathType} {$ROOT.backend.service.name}:{$ROOT.backend.service.port.number}')\" = 'Prefix storefront:80' ]"
check "Path /api/search has path type Exact and goes to Service search-api on port 8080" bash -c "[ \"\$(kubectl -n $NS get ingress bookshop -o jsonpath='{$SEARCH.pathType} {$SEARCH.backend.service.name}:{$SEARCH.backend.service.port.number}')\" = 'Exact search-api:8080' ]"
