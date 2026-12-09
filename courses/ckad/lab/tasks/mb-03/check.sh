#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=mb-03
W1IP="$(kubectl get node w1 -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}' 2>/dev/null)"

check "Service tracking-public is of type NodePort with Service port 8080" bash -c '[ "$(kubectl -n "$NS" get service tracking-public -o jsonpath="{.spec.type}/{.spec.ports[*].port}")" = "NodePort/8080" ]'
check "Its target port is the named port web and its node port is 32303" bash -c '[ "$(kubectl -n "$NS" get service tracking-public -o jsonpath="{.spec.ports[*].targetPort}/{.spec.ports[*].nodePort}")" = "web/32303" ]'
check "The EndpointSlice of the Service lists the 2 tracking-web Pods on port 80" wait_for 10 bash -c '[ "$(kubectl -n "$NS" get endpointslices -l kubernetes.io/service-name=tracking-public -o jsonpath="{.items[*].ports[*].port}")/$(kubectl -n "$NS" get endpointslices -l kubernetes.io/service-name=tracking-public -o jsonpath="{.items[*].endpoints[*].addresses[*]}" | wc -w | tr -d " ")" = "80/2" ]'
check "cp1 gets an HTTP answer from node w1 on port 32303" wait_for 10 curl -fsS -m 3 -o /dev/null "http://$W1IP:32303/"
