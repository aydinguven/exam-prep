#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-security-03

check "2 Pods of Deployment quote-api are Running and still have runAsNonRoot true in effect" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get pods -l app=quote-api --field-selector=status.phase=Running -o jsonpath='{range .items[*]}{.spec.containers[?(@.name==\"api\")].securityContext.runAsNonRoot}{.spec.securityContext.runAsNonRoot}{\"\n\"}{end}' | grep -c '^true')\" = '2' ]"
check "The process in container api runs as a user other than 0 (id -u)" wait_for 10 bash -c "u=\$(kubectl -n $NS exec deploy/quote-api -c api -- id -u) && [ -n \"\$u\" ] && [ \"\$u\" != '0' ]"
check "Deployment quote-api has 2 updated and ready replicas of busybox:1.36 running httpd" wait_for 10 bash -c "[ \"\$(kubectl -n $NS get deploy quote-api -o jsonpath='{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}/{.spec.template.spec.containers[?(@.name==\"api\")].image}/{.spec.template.spec.containers[?(@.name==\"api\")].command[0]}')\" = '2/2/2/busybox:1.36/httpd' ]"
