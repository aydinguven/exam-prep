#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=base-objects-02

check "Pod report has a single container with image busybox:1.36" bash -c "[ \"\$(kubectl -n $NS get pod report -o jsonpath='{.spec.containers[*].image}')\" = 'busybox:1.36' ]"
check "The command of the container is the single word echo" bash -c "[ \"\$(kubectl -n $NS get pod report -o jsonpath='{.spec.containers[*].command[*]}')\" = 'echo' ]"
check "The args of the container are the three items batch, 42 and done" bash -c "[ \"\$(kubectl -n $NS get pod report -o jsonpath='{range .spec.containers[*].args[*]}[{@}]{end}')\" = '[batch][42][done]' ]"
check "The restartPolicy of Pod report is Never" bash -c "[ \"\$(kubectl -n $NS get pod report -o jsonpath='{.spec.restartPolicy}')\" = 'Never' ]"
check "Pod report has finished with phase Succeeded" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pod report -o jsonpath='{.status.phase}')\" = 'Succeeded' ]"
check "The log of Pod report is exactly the line batch 42 done" wait_for 20 bash -c "[ \"\$(kubectl -n $NS logs report)\" = 'batch 42 done' ]"
