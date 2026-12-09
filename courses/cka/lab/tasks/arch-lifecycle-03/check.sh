#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export TARGET=v1.37.3

check "kubeadm on cp1 is v1.37.3" bash -c '[ "$(kubeadm version -o short)" = "$TARGET" ]'
check "kube-apiserver runs image version v1.37.3" bash -c 'kubectl -n kube-system get pod kube-apiserver-cp1 -o jsonpath="{.spec.containers[0].image}" | grep -q ":$TARGET\$"'
check "kube-controller-manager and kube-scheduler run image version v1.37.3" bash -c 'for c in kube-controller-manager kube-scheduler; do kubectl -n kube-system get pod "$c-cp1" -o jsonpath="{.spec.containers[0].image}" | grep -q ":$TARGET\$" || exit 1; done'
check "The kubelet on cp1 reports v1.37.3" bash -c '[ "$(kubectl get node cp1 -o jsonpath="{.status.nodeInfo.kubeletVersion}")" = "$TARGET" ]'
check "kubectl on cp1 is v1.37.3" bash -c 'kubectl version --client -o yaml | grep -q "gitVersion: $TARGET\$"'
check "kubeadm, kubelet and kubectl are on hold" bash -c 'for p in kubeadm kubelet kubectl; do apt-mark showhold | grep -qx "$p" || exit 1; done'
check "Node cp1 is Ready and not cordoned" bash -c '[ "$(kubectl get node cp1 -o jsonpath="{.status.conditions[?(@.type==\"Ready\")].status}")" = "True" ] && [ -z "$(kubectl get node cp1 -o jsonpath="{.spec.unschedulable}")" ]'
