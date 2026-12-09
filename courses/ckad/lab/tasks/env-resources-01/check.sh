#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-resources-01
# The resources of one container in the Pod template, as a jsonpath prefix.
API='.spec.template.spec.containers[?(@.name=="api")].resources'
AGENT='.spec.template.spec.containers[?(@.name=="log-agent")].resources'

check "Container api requests cpu 250m and memory 128Mi" bash -c "[ \"\$(kubectl -n $NS get deploy invoice-api -o jsonpath='{$API.requests.cpu}/{$API.requests.memory}')\" = '250m/128Mi' ]"
check "Container api has the limits cpu 250m and memory 128Mi" bash -c "[ \"\$(kubectl -n $NS get deploy invoice-api -o jsonpath='{$API.limits.cpu}/{$API.limits.memory}')\" = '250m/128Mi' ]"
check "Both Pods of Deployment invoice-api are ready and in QoS class Guaranteed, and container log-agent still has cpu 50m and memory 32Mi" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deploy invoice-api -o jsonpath='{$AGENT.requests.cpu}/{$AGENT.requests.memory}/{$AGENT.limits.cpu}/{$AGENT.limits.memory}')\" = '50m/32Mi/50m/32Mi' ] && [ \"\$(kubectl -n $NS get deploy invoice-api -o jsonpath='{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '2/2/2' ] && [ \"\$(kubectl -n $NS get pods -l app=invoice-api -o json | jq -r '[.items[] | select(.metadata.deletionTimestamp == null) | .status.qosClass] | join(\" \")')\" = 'Guaranteed Guaranteed' ]"
