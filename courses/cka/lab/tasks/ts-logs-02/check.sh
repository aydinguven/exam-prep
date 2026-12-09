#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "Variable DB_HOST of Deployment billing comes from key db_host of ConfigMap billing-config, which still holds db.internal" bash -c '[ "$(kubectl -n ts-logs-02 get deploy billing -o jsonpath="{.spec.template.spec.containers[0].env[?(@.name==\"DB_HOST\")].valueFrom.configMapKeyRef.name}/{.spec.template.spec.containers[0].env[?(@.name==\"DB_HOST\")].valueFrom.configMapKeyRef.key}")" = "billing-config/db_host" ] && [ "$(kubectl -n ts-logs-02 get configmap billing-config -o jsonpath="{.data.db_host}")" = "db.internal" ]'
check "The billing container logs that it connected to the database at db.internal" wait_for 75 bash -c 'kubectl -n ts-logs-02 logs -l app=billing --tail=20 | grep -q "connected to database at db.internal"'
check "Deployment billing has 1 ready replica whose container has not restarted" wait_for 30 bash -c '[ "$(kubectl -n ts-logs-02 get deploy billing -o jsonpath="{.status.readyReplicas}")" = "1" ] && [ "$(kubectl -n ts-logs-02 get pods -l app=billing -o jsonpath="{.items[*].status.containerStatuses[*].restartCount}")" = "0" ]'
