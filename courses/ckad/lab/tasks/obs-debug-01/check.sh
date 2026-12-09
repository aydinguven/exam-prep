#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-debug-01

check "Deployment docs has 2 of 2 replicas updated and ready, still with image busybox:1.36" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get deploy docs -o jsonpath='{.spec.replicas}/{.status.updatedReplicas}/{.status.readyReplicas}/{.spec.template.spec.containers[?(@.name==\"httpd\")].image}')\" = '2/2/2/busybox:1.36' ]"
check "A Pod of Deployment docs serves the page from /www on port 8080" wait_for 20 bash -c "[ \"\$(kubectl -n $NS exec deploy/docs -c httpd -- wget -qO- -T 3 http://127.0.0.1:8080/)\" = 'docs online' ]"
