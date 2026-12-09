#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-debug-03

check "Deployment renderer has 3 of 3 replicas updated and ready" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deploy renderer -o jsonpath='{.spec.replicas}/{.status.updatedReplicas}/{.status.readyReplicas}')\" = '3/3/3' ]"
check "The namespace holds exactly 3 renderer Pods and all are Running" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pods -l app=renderer -o jsonpath='{.items[*].status.phase}')\" = 'Running Running Running' ]"
check "Container render requests 250m CPU and 64Mi memory and still runs image nginx:1.27" bash -c "[ \"\$(kubectl -n $NS get deploy renderer -o jsonpath='{.spec.template.spec.containers[?(@.name==\"render\")].resources.requests.cpu}/{.spec.template.spec.containers[?(@.name==\"render\")].resources.requests.memory}/{.spec.template.spec.containers[?(@.name==\"render\")].image}')\" = '250m/64Mi/nginx:1.27' ]"
