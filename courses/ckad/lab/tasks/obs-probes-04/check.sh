#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-probes-04
D="kubectl -n $NS get deployment web -o"
C='.spec.template.spec.containers[?(@.name=="nginx")]'

check "Deployment web still has 1 ready replica with image nginx:1.27" wait_for 90 bash -c "[ \"\$($D jsonpath='{.spec.replicas}/{.status.readyReplicas}/{.status.updatedReplicas}/{.spec.template.spec.containers[*].image}')\" = '1/1/1/nginx:1.27' ]"
check "The container nginx has a postStart hook" bash -c "[ -n \"\$($D jsonpath='{$C.lifecycle.postStart}')\" ]"
check "The container nginx has a preStop hook that waits 5 seconds" bash -c "P=\"\$($D jsonpath='{$C.lifecycle.preStop.sleep.seconds}|{$C.lifecycle.preStop.exec.command[*]}')\"; case \"\$P\" in '5|'*) exit 0 ;; esac; echo \"\$P\" | grep -Eq 'sleep 5([^0-9.]|\$)'"
check "The Pod template sets terminationGracePeriodSeconds to 45" bash -c "[ \"\$($D jsonpath='{.spec.template.spec.terminationGracePeriodSeconds}')\" = '45' ]"
check "In the running Pod the file /usr/share/nginx/html/ready.txt contains started" wait_for 60 bash -c "[ \"\$(kubectl -n $NS exec deploy/web -c nginx -- cat /usr/share/nginx/html/ready.txt | tr -d '[:space:]')\" = 'started' ]"
