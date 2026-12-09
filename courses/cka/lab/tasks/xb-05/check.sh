#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-05
DIR=/opt/cka/xb-05

check "All three containers of the report Pod are ready" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pods -l app=report -o jsonpath='{.items[*].status.containerStatuses[*].ready}')\" = 'true true true' ]"
check "Secret app-secret has the key API_TOKEN with value s3cr3t-token and kept its other keys" bash -c "[ \"\$(kubectl -n $NS get secret app-secret -o jsonpath='{.data.API_TOKEN}' | base64 -d)\" = 's3cr3t-token' ] && [ \"\$(kubectl -n $NS get secret app-secret -o jsonpath='{.data.DB_USER}' | base64 -d)\" = 'report' ] && [ \"\$(kubectl -n $NS get secret app-secret -o jsonpath='{.data.DB_PASSWORD}' | base64 -d)\" = 'pa55w0rd' ]"
check "Container exporter runs and still reads API_TOKEN from the Secret" bash -c "[ \"\$(kubectl -n $NS get deployment report -o jsonpath='{.spec.template.spec.containers[*].env[*].valueFrom.secretKeyRef.key}')\" = 'DB_USER API_TOKEN' ] && [ \"\$(kubectl -n $NS exec deploy/report -c exporter -- printenv API_TOKEN)\" = 's3cr3t-token' ]"
check "File failed-container.txt names the container exporter" bash -c "[ \"\$(tr -d '[:space:]' <$DIR/failed-container.txt)\" = 'exporter' ]"
check "File worker-errors.log holds the ERROR lines of container worker and nothing else" bash -c "grep -q 'worker: ERROR code=WX-4471' $DIR/worker-errors.log && ! grep -v 'ERROR' $DIR/worker-errors.log | grep -q '[^[:space:]]'"
