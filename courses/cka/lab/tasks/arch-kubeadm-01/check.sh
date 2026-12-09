#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export F=/opt/cka/arch-kubeadm-01/join.sh
# Token id (the part before the dot) of the first bootstrap token found in the file.
export TID="$(grep -oE '[a-z0-9]{6}\.[a-z0-9]{16}' "$F" 2>/dev/null | head -1 | cut -d. -f1)"

check "join.sh contains a kubeadm join command for the API server on port 6443" grep -Eq 'kubeadm join [^ ]+:6443' "$F"
check "The token in join.sh exists as a bootstrap token in the cluster" bash -c '[ -n "$TID" ] && kubectl -n kube-system get secret "bootstrap-token-$TID"'
check "The token expires within 2 hours" bash -c '[ -n "$TID" ] && E="$(kubectl -n kube-system get secret "bootstrap-token-$TID" -o jsonpath="{.data.expiration}" | base64 -d)" && [ -n "$E" ] && [ "$(( $(date -d "$E" +%s) - $(date +%s) ))" -le 7200 ]'
check "join.sh carries the correct CA certificate hash" bash -c 'H="$(openssl x509 -pubkey -noout -in /etc/kubernetes/pki/ca.crt | openssl pkey -pubin -outform der | openssl dgst -sha256 -hex | sed "s/^.* //")" && [ -n "$H" ] && grep -q -- "--discovery-token-ca-cert-hash sha256:$H" "$F"'
