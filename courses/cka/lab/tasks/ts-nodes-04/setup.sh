#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-nodes-04

fresh_ns "$NS"
kubectl cordon w1 >/dev/null
kubectl taint node w2 maintenance=planned:NoSchedule --overwrite >/dev/null

kubectl -n "$NS" create deployment web --image=nginx:1.27 --replicas=3 >/dev/null
wait_for 30 bash -c "[ \"\$(kubectl -n $NS get pods --field-selector=status.phase=Pending -o name | wc -l)\" -ge 3 ]"
