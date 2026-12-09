#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "Ingress site uses ingressClassName traefik" bash -c '[ "$(kubectl -n xa-12 get ingress site -o jsonpath="{.spec.ingressClassName}")" = "traefik" ]'
check "The rules apply to host site.xa-12.test" bash -c '[ "$(kubectl -n xa-12 get ingress site -o jsonpath="{.spec.rules[*].host}" | tr " " "\n" | sort -u)" = "site.xa-12.test" ]'
check "Path /api of type Prefix goes to Service api port 8080" bash -c '[ "$(kubectl -n xa-12 get ingress site -o jsonpath="{.spec.rules[*].http.paths[?(@.path==\"/api\")].pathType}/{.spec.rules[*].http.paths[?(@.path==\"/api\")].backend.service.name}/{.spec.rules[*].http.paths[?(@.path==\"/api\")].backend.service.port.number}")" = "Prefix/api/8080" ]'
check "Path / of type Prefix goes to Service web port 80" bash -c '[ "$(kubectl -n xa-12 get ingress site -o jsonpath="{.spec.rules[*].http.paths[?(@.path==\"/\")].pathType}/{.spec.rules[*].http.paths[?(@.path==\"/\")].backend.service.name}/{.spec.rules[*].http.paths[?(@.path==\"/\")].backend.service.port.number}")" = "Prefix/web/80" ]'
