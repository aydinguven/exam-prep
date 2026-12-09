#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=xb-04

check "DaemonSet node-agent runs container agent with image busybox:1.36 and Pod label app=node-agent" bash -c "[ \"\$(kubectl -n $NS get daemonset node-agent -o jsonpath='{.spec.template.spec.containers[0].name} {.spec.template.spec.containers[0].image} {.spec.template.metadata.labels.app}')\" = 'agent busybox:1.36 node-agent' ]"
check "A node-agent Pod is Running on the control plane node cp1" wait_for 60 bash -c "kubectl -n $NS get pods -l app=node-agent --field-selector spec.nodeName=cp1,status.phase=Running -o name | grep -q ."
check "A node-agent Pod is Running on w1" wait_for 60 bash -c "kubectl -n $NS get pods -l app=node-agent --field-selector spec.nodeName=w1,status.phase=Running -o name | grep -q ."
check "The container requests 50m CPU and 32Mi memory" bash -c "[ \"\$(kubectl -n $NS get daemonset node-agent -o jsonpath='{.spec.template.spec.containers[0].resources.requests.cpu} {.spec.template.spec.containers[0].resources.requests.memory}')\" = '50m 32Mi' ]"
check "Host directory /var/log is mounted read-only at /host/log" bash -c '[ "$(kubectl -n xb-04 get daemonset node-agent -o jsonpath="{.spec.template.spec.containers[0].volumeMounts[?(@.mountPath==\"/host/log\")].readOnly}")" = "true" ] && kubectl -n xb-04 get daemonset node-agent -o jsonpath="{.spec.template.spec.volumes[*].hostPath.path}" | grep -Eqw "/var/log/?"'
