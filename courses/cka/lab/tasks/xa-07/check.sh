#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DB_IP="$(kubectl -n xa-07 get svc db -o jsonpath='{.spec.clusterIP}' 2>/dev/null)"
# Runs inside a client Pod: prints OPEN when the database answers, BLOCKED when it does not.
export PROBE="for i in 1 2 3; do timeout 5 wget -qO- -T 3 http://$DB_IP 2>/dev/null | grep -q db-ok && echo OPEN && exit 0; sleep 2; done; echo BLOCKED"
export RUN="--rm -i --restart=Never --quiet --image=busybox:1.36"

check "NetworkPolicy default-deny selects all Pods and allows no ingress" bash -c '[ -z "$(kubectl -n xa-07 get networkpolicy default-deny -o jsonpath="{.spec.podSelector.matchLabels}{.spec.podSelector.matchExpressions}{.spec.ingress}" | tr -d "{}[]")" ] && kubectl -n xa-07 get networkpolicy default-deny -o jsonpath="{.spec.policyTypes}" | grep -q Ingress'
check "NetworkPolicy db-allow-api protects app=db and allows app=api on TCP port 80" bash -c '[ "$(kubectl -n xa-07 get networkpolicy db-allow-api -o jsonpath="{.spec.podSelector.matchLabels.app}/{.spec.ingress[0].from[0].podSelector.matchLabels.app}/{.spec.ingress[0].ports[0].port}")" = "db/api/80" ] && [ "$(kubectl -n xa-07 get networkpolicy db-allow-api -o jsonpath="{.spec.ingress[0].ports[0].protocol}")" != "UDP" ]'
check "A Pod labelled app=api in xa-07 reaches db while a Pod labelled app=web is blocked" bash -c 'kubectl -n xa-07 delete pod xa-07-probe-a xa-07-probe-w --ignore-not-found --now; a=$(timeout 90 kubectl -n xa-07 run xa-07-probe-a --labels=app=api $RUN </dev/null -- sh -c "$PROBE"); w=$(timeout 90 kubectl -n xa-07 run xa-07-probe-w --labels=app=web $RUN </dev/null -- sh -c "$PROBE"); kubectl -n xa-07 delete pod xa-07-probe-a xa-07-probe-w --ignore-not-found --now; echo "$a" | grep -q OPEN && echo "$w" | grep -q BLOCKED'
check "A Pod labelled app=api in namespace default is blocked" bash -c 'kubectl -n default delete pod xa-07-probe --ignore-not-found --now; o=$(timeout 90 kubectl -n default run xa-07-probe --labels=app=api $RUN </dev/null -- sh -c "$PROBE"); kubectl -n default delete pod xa-07-probe --ignore-not-found --now; echo "$o" | grep -q BLOCKED'
