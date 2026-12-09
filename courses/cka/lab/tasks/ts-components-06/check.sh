#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=ts-components-06

check "The manifest /etc/kubernetes/manifests/guard.yaml exists on w1" on_node w1 "test -f /etc/kubernetes/manifests/guard.yaml"
check "Pod guard-w1 is Running in namespace ts-components-06" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get pod guard-w1 -o jsonpath='{.status.phase}')\" = 'Running' ]"
check "Pod guard-w1 is a static Pod (a mirror Pod created by the kubelet)" bash -c "[ -n \"\$(kubectl -n $NS get pod guard-w1 -o jsonpath='{.metadata.annotations.kubernetes\.io/config\.mirror}')\" ]"
check "Pod guard-w1 runs image nginx:1.27" bash -c "[ \"\$(kubectl -n $NS get pod guard-w1 -o jsonpath='{.spec.containers[0].image}')\" = 'nginx:1.27' ]"
