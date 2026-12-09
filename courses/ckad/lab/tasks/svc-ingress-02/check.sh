#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-ingress-02
# Path entries are selected by host and path, not by position, so their order does not matter.
A='.spec.rules[?(@.host=="portal.example.com")].http.paths[?(@.path=="/api")]'
S='.spec.rules[?(@.host=="portal.example.com")].http.paths[?(@.path=="/status")]'
T='.spec.tls[?(@.secretName=="portal-tls")]'

check "Ingress portal uses the IngressClass traefik" bash -c "[ \"\$(kubectl -n $NS get ingress portal -o jsonpath='{.spec.ingressClassName}')\" = 'traefik' ]"
check "Every rule of Ingress portal is for host portal.example.com" bash -c "[ \"\$(kubectl -n $NS get ingress portal -o jsonpath='{.spec.rules[*].host}' | tr ' ' '\n' | sort -u | xargs)\" = 'portal.example.com' ]"
check "Path /api of that host has path type Prefix and goes to Service api on port 8080" bash -c "[ \"\$(kubectl -n $NS get ingress portal -o jsonpath='{$A.pathType} {$A.backend.service.name}:{$A.backend.service.port.number}')\" = 'Prefix api:8080' ]"
check "Path /status of that host has path type Exact and goes to Service status on port 9090" bash -c "[ \"\$(kubectl -n $NS get ingress portal -o jsonpath='{$S.pathType} {$S.backend.service.name}:{$S.backend.service.port.number}')\" = 'Exact status:9090' ]"
check "Ingress portal has no path other than /api and /status" bash -c "[ \"\$(kubectl -n $NS get ingress portal -o jsonpath='{.spec.rules[*].http.paths[*].path}' | tr ' ' '\n' | sort | xargs)\" = '/api /status' ]"
check "The TLS entry that uses Secret portal-tls covers host portal.example.com" bash -c "[ \"\$(kubectl -n $NS get ingress portal -o jsonpath='{$T.hosts[*]}')\" = 'portal.example.com' ]"
