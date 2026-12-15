#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=net-services-04
E="kubectl -n $NS get endpointslices.discovery.k8s.io legacy-db-1 -o"

check "Service legacy-db has no selector and a port named db with number 5432" bash -c "[ \"\$(kubectl -n $NS get service legacy-db -o jsonpath='{.spec.selector}/{.spec.ports[*].name}/{.spec.ports[*].port}')\" = '/db/5432' ]"
check "EndpointSlice legacy-db-1 carries the label kubernetes.io/service-name=legacy-db" bash -c "$E name && kubectl -n $NS get endpointslices.discovery.k8s.io -l kubernetes.io/service-name=legacy-db -o name | grep -qx 'endpointslice.discovery.k8s.io/legacy-db-1'"
check "EndpointSlice legacy-db-1 has address type IPv4 and the address 10.250.0.10" bash -c "[ \"\$($E jsonpath='{.addressType}/{.endpoints[*].addresses[*]}')\" = 'IPv4/10.250.0.10' ]"
check "EndpointSlice legacy-db-1 has a port named db with number 5432" bash -c "[ \"\$($E jsonpath='{.ports[*].name}/{.ports[*].port}')\" = 'db/5432' ]"
