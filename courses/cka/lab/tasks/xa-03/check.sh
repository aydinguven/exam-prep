#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
W1_IP="$(kubectl get node w1 -o jsonpath='{.status.addresses[?(@.type=="InternalIP")].address}' 2>/dev/null)"
export W1_IP

check "Service web-np is of type NodePort with port 80 and nodePort 32103" bash -c '[ "$(kubectl -n xa-03 get svc web-np -o jsonpath="{.spec.type}/{.spec.ports[0].port}/{.spec.ports[0].targetPort}/{.spec.ports[0].nodePort}")" = "NodePort/80/80/32103" ]'
check "Service web-np has the 2 Pods of Deployment web as endpoints" bash -c '[ "$(kubectl -n xa-03 get endpointslices -l kubernetes.io/service-name=web-np -o jsonpath="{.items[*].endpoints[*].addresses[*]}" | wc -w)" -eq 2 ]'
check "The web page is served on port 32103 of node w1" bash -c 'kubectl -n xa-03 delete pod xa-03-probe --ignore-not-found --now; out=$(timeout 90 kubectl -n xa-03 run xa-03-probe --rm -i --restart=Never --quiet --image=busybox:1.36 </dev/null -- sh -c "timeout 5 wget -qO- -T 3 http://$W1_IP:32103"); kubectl -n xa-03 delete pod xa-03-probe --ignore-not-found --now; echo "$out" | grep -q web-ok'
