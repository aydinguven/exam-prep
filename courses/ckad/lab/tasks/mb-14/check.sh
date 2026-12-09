#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=mb-14
# The path entries are selected by host and path, not by position.
export API='.spec.rules[?(@.host=="track.parcels.example.com")].http.paths[?(@.path=="/api")]'
export WEB='.spec.rules[?(@.host=="track.parcels.example.com")].http.paths[?(@.path=="/")]'
# jq over [Ingress, ServiceList]: "<class> <hosts> <path>=<service>:<backend port if the Service exposes it, else none> ... <service>:<port>><targetPort> ..."
export RESOLVE='.[0] as $ing | .[1] as $svc | "\($ing.spec.ingressClassName) \([$ing.spec.rules[].host] | join(",")) \([$ing.spec.rules[].http.paths[] | .path as $p | .backend.service as $b | ([$svc.items[] | select(.metadata.name == $b.name) | .spec.ports[] | select(.port == $b.port.number) | .port] | first // "none") as $port | "\($p)=\($b.name):\($port)"] | sort | join(" ")) \([$svc.items[] | "\(.metadata.name):\([.spec.ports[] | "\(.port)>\(.targetPort)"] | join(","))"] | sort | join(" "))"'

check "Path /api of host track.parcels.example.com has path type Prefix and points at Service portal-api port 9000" bash -c '[ "$(kubectl -n "$NS" get ingress portal -o jsonpath="{$API.pathType} {$API.backend.service.name}:{$API.backend.service.port.number}")" = "Prefix portal-api:9000" ]'
check "Path / of host track.parcels.example.com has path type Prefix and points at Service portal-web port 8080" bash -c '[ "$(kubectl -n "$NS" get ingress portal -o jsonpath="{$WEB.pathType} {$WEB.backend.service.name}:{$WEB.backend.service.port.number}")" = "Prefix portal-web:8080" ]'
check "Class traefik and the host are kept, every backend port is a port its Service exposes, and the Services are unchanged" bash -c '[ "$({ kubectl -n "$NS" get ingress portal -o json && kubectl -n "$NS" get services -o json; } | jq -rs "$RESOLVE")" = "traefik track.parcels.example.com /=portal-web:8080 /api=portal-api:9000 portal-api:9000>80 portal-web:8080>80" ]'
