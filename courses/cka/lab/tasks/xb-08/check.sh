#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-08
RUN="timeout 60 kubectl -n $NS run --rm -i --restart=Never --image=busybox:1.36"
DEL="kubectl -n $NS delete pod --ignore-not-found --timeout=20s"

check "Service web-headless is headless, selects app=web and maps port http 80 to the named target port http" bash -c "[ \"\$(kubectl -n $NS get service web-headless -o jsonpath='{.spec.clusterIP} {.spec.selector.app} {.spec.ports[0].name} {.spec.ports[0].port} {.spec.ports[0].targetPort}')\" = 'None web http 80 http' ]"
check "Pod web-0 answers under its own DNS name web-0.web-headless" bash -c "$DEL xb08-probe-a; $RUN xb08-probe-a -- wget -qO- -T 3 http://web-0.web-headless.xb-08.svc.cluster.local </dev/null; rc=\$?; $DEL xb08-probe-a; exit \$rc"
check "Service web is a ClusterIP Service that selects app=web and maps port http 8080 to the named target port http" bash -c "[ \"\$(kubectl -n $NS get service web -o jsonpath='{.spec.type} {.spec.selector.app} {.spec.ports[0].name} {.spec.ports[0].port} {.spec.ports[0].targetPort}')\" = 'ClusterIP web http 8080 http' ] && [ \"\$(kubectl -n $NS get service web -o jsonpath='{.spec.clusterIP}')\" != 'None' ]"
check "Service web answers on port 8080 from inside the cluster" bash -c "$DEL xb08-probe-b; $RUN xb08-probe-b -- wget -qO- -T 3 http://web:8080 </dev/null; rc=\$?; $DEL xb08-probe-b; exit \$rc"
check "File pod-dns.txt holds the DNS name of Pod web-1" bash -c "[ \"\$(tr -d '[:space:]' </opt/cka/xb-08/pod-dns.txt | sed 's/\.\$//')\" = 'web-1.web-headless.xb-08.svc.cluster.local' ]"
