#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export GW=gateways.gateway.networking.k8s.io
export RT=httproutes.gateway.networking.k8s.io

check "Gateway web-gw uses GatewayClass traefik" bash -c '[ "$(kubectl -n xa-16 get $GW web-gw -o jsonpath="{.spec.gatewayClassName}")" = "traefik" ]'
check "Gateway web-gw has a listener http with protocol HTTP on port 80" bash -c '[ "$(kubectl -n xa-16 get $GW web-gw -o jsonpath="{.spec.listeners[?(@.name==\"http\")].protocol}/{.spec.listeners[?(@.name==\"http\")].port}")" = "HTTP/80" ]'
check "HTTPRoute store-route is attached to Gateway web-gw" bash -c '[ "$(kubectl -n xa-16 get $RT store-route -o jsonpath="{.spec.parentRefs[*].name}")" = "web-gw" ]'
check "HTTPRoute store-route applies to hostname store.xa-16.test" bash -c '[ "$(kubectl -n xa-16 get $RT store-route -o jsonpath="{.spec.hostnames[*]}")" = "store.xa-16.test" ]'
check "The route sends path prefix /shop to Service store on port 80" bash -c '[ "$(kubectl -n xa-16 get $RT store-route -o jsonpath="{.spec.rules[0].matches[0].path.type}{.spec.rules[0].matches[0].path.value}/{.spec.rules[0].backendRefs[0].name}/{.spec.rules[0].backendRefs[0].port}")" = "PathPrefix/shop/store/80" ]'
