#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export F=/opt/cka/arch-lifecycle-04/expiration.txt
export B=/root/cka-backup/arch-lifecycle-04
export PKI=/etc/kubernetes/pki

check "expiration.txt contains the output of the kubeadm expiration check" bash -c 'grep -q "CERTIFICATE AUTHORITY" "$F" && grep -q "apiserver-kubelet-client" "$F" && grep -q "front-proxy-ca" "$F"'
check "/etc/kubernetes/pki/apiserver.crt was renewed" bash -c '[ -s "$B/apiserver.serial" ] && [ "$(openssl x509 -in "$PKI/apiserver.crt" -noout -serial)" != "$(cat "$B/apiserver.serial")" ]'
check "The new apiserver.crt is signed by the cluster CA" openssl verify -CAfile "$PKI/ca.crt" "$PKI/apiserver.crt"
check "The front-proxy-client certificate was not renewed" bash -c '[ -s "$B/front-proxy-client.serial" ] && [ "$(openssl x509 -in "$PKI/front-proxy-client.crt" -noout -serial)" = "$(cat "$B/front-proxy-client.serial")" ]'
check "The API server answers" wait_for 60 kubectl get --raw /readyz
