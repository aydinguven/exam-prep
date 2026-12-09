#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-monitor-02
DIR=/opt/ckad/obs-monitor-02

check "restarts.txt contains only the name of the Pod with the most restarts" bash -c "[ \"\$(tr -d '[:space:]' < $DIR/restarts.txt)\" = 'sync-worker' ]"
check "qos.txt contains the QoS class of Pod billing" bash -c "[ \"\$(tr -d '[:space:]' < $DIR/qos.txt)\" = 'Burstable' ]"
check "node.txt contains the name of the node Pod pricing runs on" bash -c "want=\"\$(kubectl -n $NS get pod pricing -o jsonpath='{.spec.nodeName}')\"; [ -n \"\$want\" ] && [ \"\$(tr -d '[:space:]' < $DIR/node.txt)\" = \"\$want\" ]"
check "warning.txt contains the reason of the most recent Warning event of Pod exporter" bash -c "[ \"\$(tr -d '[:space:]' < $DIR/warning.txt)\" = 'FailedMount' ]"
