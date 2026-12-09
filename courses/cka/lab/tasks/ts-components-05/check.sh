#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-components-05

check "All kube-proxy Pods are up to date and ready" wait_for 30 bash -c 's=$(kubectl -n kube-system get ds kube-proxy -o jsonpath="{.status.desiredNumberScheduled} {.status.updatedNumberScheduled} {.status.numberReady}") && set -- $s && [ "$#" -eq 3 ] && [ "$1" -gt 0 ] && [ "$1" = "$2" ] && [ "$1" = "$3" ]'
check "Service web answers on its cluster IP from cp1" bash -c "ip=\$(kubectl -n $NS get svc web -o jsonpath='{.spec.clusterIP}') && [ -n \"\$ip\" ] && wait_for 20 timeout 3 bash -c \"echo >/dev/tcp/\$ip/80\""
