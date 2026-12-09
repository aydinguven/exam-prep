#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=mb-04
# jsonpath: every address behind a Service, taken from its EndpointSlices
export ADDR='{.items[*].endpoints[*].addresses[*]}'

check "Deployment dispatch-green has 3 ready replicas of image nginx:1.28" wait_for 20 bash -c '[ "$(kubectl -n "$NS" get deployment dispatch-green -o jsonpath="{.spec.template.spec.containers[*].image} {.spec.replicas}/{.status.readyReplicas}")" = "nginx:1.28 3/3" ]'
check "The Pods of dispatch-green carry the labels app=dispatch and version=green" bash -c '[ "$(kubectl -n "$NS" get deployment dispatch-green -o jsonpath="{.spec.template.metadata.labels.app}/{.spec.template.metadata.labels.version}")" = "dispatch/green" ]'
check "Service dispatch selects version=green" bash -c '[ "$(kubectl -n "$NS" get service dispatch -o jsonpath="{.spec.selector.version}")" = "green" ]'
check "The EndpointSlice of Service dispatch holds exactly the 3 green Pod IPs" wait_for 20 bash -c 'G="$(kubectl -n "$NS" get pods -l app=dispatch,version=green -o jsonpath="{.items[*].status.podIP}" | tr " " "\n" | sort | xargs)"; E="$(kubectl -n "$NS" get endpointslices -l kubernetes.io/service-name=dispatch -o jsonpath="$ADDR" | tr " " "\n" | sort | xargs)"; [ "$(echo $G | wc -w)" -eq 3 ] && [ "$E" = "$G" ]'
check "Deployment dispatch-blue still has 3 ready replicas of nginx:1.27 and none of its Pods is behind the Service" bash -c '[ "$(kubectl -n "$NS" get deployment dispatch-blue -o jsonpath="{.spec.template.spec.containers[0].image} {.status.readyReplicas}")" = "nginx:1.27 3" ] || exit 1; E="$(kubectl -n "$NS" get endpointslices -l kubernetes.io/service-name=dispatch -o jsonpath="$ADDR")"; [ -n "$E" ] || exit 1; for ip in $(kubectl -n "$NS" get pods -l app=dispatch,version=blue -o jsonpath="{.items[*].status.podIP}"); do case " $E " in *" $ip "*) echo "blue Pod $ip is still behind the Service"; exit 1 ;; esac; done'
