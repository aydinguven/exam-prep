#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
SVC_IP="$(kubectl -n xa-09 get svc orders -o jsonpath='{.spec.clusterIP}' 2>/dev/null)"
export SVC_IP

check "Service orders is ClusterIP on port 80 and has 2 endpoints" bash -c '[ "$(kubectl -n xa-09 get svc orders -o jsonpath="{.spec.type}/{.spec.ports[0].port}")" = "ClusterIP/80" ] && [ "$(kubectl -n xa-09 get endpointslices -l kubernetes.io/service-name=orders -o jsonpath="{.items[*].endpoints[*].addresses[*]}" | wc -w)" -eq 2 ]'
check "The Service selector matches the unchanged Pod label app=orders" bash -c '[ "$(kubectl -n xa-09 get svc orders -o jsonpath="{.spec.selector.app}")/$(kubectl -n xa-09 get deploy orders -o jsonpath="{.spec.template.metadata.labels.app}/{.status.readyReplicas}")" = "orders/orders/2" ]'
check "A client Pod gets the orders page through the Service" bash -c 'kubectl -n xa-09 delete pod xa-09-probe --ignore-not-found --now; out=$(timeout 90 kubectl -n xa-09 run xa-09-probe --rm -i --restart=Never --quiet --image=busybox:1.36 </dev/null -- sh -c "timeout 5 wget -qO- -T 3 http://$SVC_IP:80"); kubectl -n xa-09 delete pod xa-09-probe --ignore-not-found --now; echo "$out" | grep -q orders-ok'
