#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export F=/opt/cka/arch-interfaces-01/w1-runtime.txt
export RT="$(kubectl get node w1 -o jsonpath='{.status.nodeInfo.containerRuntimeVersion}')"
# The runtime uses the first CNI configuration file in alphabetical order.
export CNI="$(on_node w1 'ls /etc/cni/net.d | grep -E "\.(conflist|conf|json)$" | LC_ALL=C sort | head -1' 2>/dev/null)"

check "w1-runtime.txt has the runtime version that node w1 reports" bash -c '[ -n "$RT" ] && tr -d " \r" < "$F" | grep -qxF "runtimeVersion=$RT"'
check "w1-runtime.txt has the containerd CRI socket as a unix:// URL" bash -c 'tr -d " \r" < "$F" | grep -Eqx "runtimeEndpoint=unix://(/var)?/run/containerd/containerd\.sock"'
check "w1-runtime.txt names the active CNI configuration file on w1" bash -c '[ -n "$CNI" ] && tr -d " \r" < "$F" | grep -qxF "cniConfigFile=$CNI"'
check "w1-runtime.txt names the type of the first CNI plugin" bash -c 'tr -d " \r" < "$F" | grep -qx "cniPluginType=calico"'
