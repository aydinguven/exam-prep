#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-ingress-03
# The path entry is selected by host and path, not by position.
P='.spec.rules[?(@.host=="pay.example.com")].http.paths[?(@.path=="/checkout")]'

check "Path /checkout of host pay.example.com points at Service checkout-svc" bash -c "[ \"\$(kubectl -n $NS get ingress checkout -o jsonpath='{$P.backend.service.name}')\" = 'checkout-svc' ]"
check "Class traefik, path type Prefix and backend port 8080 are unchanged on the corrected rule" bash -c "[ \"\$(kubectl -n $NS get ingress checkout -o jsonpath='{.spec.ingressClassName} {.spec.rules[*].host} {.spec.rules[*].http.paths[*].path} {$P.pathType} {$P.backend.service.name}:{$P.backend.service.port.number}')\" = 'traefik pay.example.com /checkout Prefix checkout-svc:8080' ]"
check "Service checkout-svc is still the only Service in the namespace and the Ingress backend leads to its 2 Pods" bash -c "[ \"\$(kubectl -n $NS get services -o jsonpath='{.items[*].metadata.name}:{.items[*].spec.ports[*].port}')\" = 'checkout-svc:8080' ] && [ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=\$(kubectl -n $NS get ingress checkout -o jsonpath='{$P.backend.service.name}') -o jsonpath='{.items[*].endpoints[*].addresses[*]}' | wc -w)\" -eq 2 ]"
