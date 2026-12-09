#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=ma-11

check "Deployment mailer has 2 available replicas" wait_for 60 bash -c '[ "$(kubectl -n "$NS" get deploy mailer -o jsonpath="{.spec.replicas}/{.status.availableReplicas}")" = "2/2" ]'
check "The Pods run image busybox:1.36 and have not restarted" wait_for 60 bash -c '[ "$(kubectl -n "$NS" get deploy mailer -o jsonpath="{.spec.template.spec.containers[0].image}/{.status.availableReplicas}")" = "busybox:1.36/2" ] && [ "$(kubectl -n "$NS" get pods -l app=mailer -o jsonpath="{.items[*].status.containerStatuses[*].restartCount}" | tr " " "\n" | sort -u)" = "0" ]'
check "The container log shows mailer ready and no shell error" wait_for 30 bash -c '[ "$(kubectl -n "$NS" get deploy mailer -o jsonpath="{.status.availableReplicas}")" = "2" ] && l="$(kubectl -n "$NS" logs deploy/mailer 2>&1)" && echo "$l" | grep -q "mailer ready" && ! echo "$l" | grep -qi "syntax error"'
