#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=svc-services-03
# InternalIP of the first worker node, looked up now.
NODE_IP="$(kubectl get nodes -l '!node-role.kubernetes.io/control-plane' -o jsonpath='{.items[0].status.addresses[?(@.type=="InternalIP")].address}')"

check "Service storefront-ext is of type NodePort" bash -c "[ \"\$(kubectl -n $NS get service storefront-ext -o jsonpath='{.spec.type}')\" = 'NodePort' ]"
check "The port entry with node port 32103 has Service port 8080" bash -c "[ \"\$(kubectl -n $NS get service storefront-ext -o jsonpath='{.spec.ports[?(@.nodePort==32103)].port}')\" = '8080' ]"
check "The EndpointSlice of storefront-ext points at port 80 on the 2 storefront Pods" wait_for 20 bash -c "[ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=storefront-ext -o jsonpath='{.items[*].ports[*].port}')\" = '80' ] && [ \"\$(kubectl -n $NS get endpointslices -l kubernetes.io/service-name=storefront-ext -o jsonpath='{.items[*].endpoints[*].addresses[*]}' | wc -w)\" -eq 2 ]"
check "A request from cp1 to the address of a worker node on port 32103 is answered" wait_for 20 bash -c "[ \"\$(curl -s -o /dev/null -m 5 -w '%{http_code}' http://$NODE_IP:32103/)\" = '200' ]"
