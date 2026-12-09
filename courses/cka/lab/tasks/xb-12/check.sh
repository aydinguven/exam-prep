#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-12
RULES="kubectl -n $NS get httproutes.gateway.networking.k8s.io web -o jsonpath='{range .spec.rules[*]}{.matches[*].path.type}:{.matches[*].path.value}={.backendRefs[*].name}:{.backendRefs[*].port}{\"\\n\"}{end}'"

check "Gateway web-gw uses GatewayClass traefik with an HTTP listener named http on port 80 for shop.xb-12.example" bash -c "[ \"\$(kubectl -n $NS get gateways.gateway.networking.k8s.io web-gw -o jsonpath='{.spec.gatewayClassName} {.spec.listeners[0].name} {.spec.listeners[0].protocol} {.spec.listeners[0].port} {.spec.listeners[0].hostname}')\" = 'traefik http HTTP 80 shop.xb-12.example' ]"
check "HTTPRoute web is attached to Gateway web-gw for host shop.xb-12.example" bash -c "[ \"\$(kubectl -n $NS get httproutes.gateway.networking.k8s.io web -o jsonpath='{.spec.parentRefs[*].name} {.spec.hostnames[*]}')\" = 'web-gw shop.xb-12.example' ]"
check "HTTPRoute web sends path prefix /api to Service api on port 8080" bash -c "$RULES | grep -qx 'PathPrefix:/api=api:8080'"
check "HTTPRoute web sends path prefix / to Service shop on port 80" bash -c "$RULES | grep -qx 'PathPrefix:/=shop:80'"
check "Ingress web is removed and the Gateway and HTTPRoute exist" bash -c "kubectl -n $NS get gateways.gateway.networking.k8s.io web-gw && kubectl -n $NS get httproutes.gateway.networking.k8s.io web && ! kubectl -n $NS get ingress web"
