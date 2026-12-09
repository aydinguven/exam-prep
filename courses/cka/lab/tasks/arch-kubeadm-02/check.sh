#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export F=/opt/cka/arch-kubeadm-02/cluster-info.txt
CC="$(kubectl -n kube-system get configmap kubeadm-config -o jsonpath='{.data.ClusterConfiguration}')"
export VER="$(printf '%s\n' "$CC" | awk '$1=="kubernetesVersion:"{print $2}')"
export POD="$(printf '%s\n' "$CC" | awk '$1=="podSubnet:"{print $2}')"
export SVC="$(printf '%s\n' "$CC" | awk '$1=="serviceSubnet:"{print $2}')"
export CAY="$(openssl x509 -in /etc/kubernetes/pki/ca.crt -noout -enddate | awk '{print $(NF-1)}')"
export APY="$(openssl x509 -in /etc/kubernetes/pki/apiserver.crt -noout -enddate | awk '{print $(NF-1)}')"

check "cluster-info.txt has the kubernetesVersion from the kubeadm-config ConfigMap" bash -c '[ -n "$VER" ] && tr -d " \r" < "$F" | grep -qx "kubernetesVersion=$VER"'
check "cluster-info.txt has the correct podSubnet" bash -c '[ -n "$POD" ] && tr -d " \r" < "$F" | grep -qx "podSubnet=$POD"'
check "cluster-info.txt has the correct serviceSubnet" bash -c '[ -n "$SVC" ] && tr -d " \r" < "$F" | grep -qx "serviceSubnet=$SVC"'
check "cluster-info.txt has the year the cluster CA expires" bash -c '[ -n "$CAY" ] && tr -d " \r" < "$F" | grep -qx "caExpiryYear=$CAY"'
check "cluster-info.txt has the year the API server certificate expires" bash -c '[ -n "$APY" ] && tr -d " \r" < "$F" | grep -qx "apiserverExpiryYear=$APY"'
