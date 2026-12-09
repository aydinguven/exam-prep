#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/cka/xb-11
SUBNET="$(kubectl -n kube-system get configmap kubeadm-config -o jsonpath='{.data.ClusterConfiguration}' 2>/dev/null | awk '$1=="podSubnet:"{print $2}' | tr -d '"')"
TOKEN="$(grep -oE '[a-z0-9]{6}\.[a-z0-9]{16}' "$DIR/join.sh" 2>/dev/null | head -1)"
TOKEN_ID="${TOKEN%%.*}"
CA_HASH="$(openssl x509 -pubkey -noout -in /etc/kubernetes/pki/ca.crt 2>/dev/null | openssl pkey -pubin -outform der 2>/dev/null | openssl dgst -sha256 -hex | awk '{print $NF}')"

check "File certs.txt lists the expiry of the kubeadm-managed certificates" bash -c "grep -q 'apiserver-kubelet-client' $DIR/certs.txt && grep -q 'front-proxy-ca' $DIR/certs.txt && grep -q 'RESIDUAL TIME' $DIR/certs.txt"
check "File pod-subnet.txt holds the Pod subnet from the kubeadm cluster configuration" bash -c "[ -n '$SUBNET' ] && [ \"\$(tr -d '[:space:]' <$DIR/pod-subnet.txt)\" = '$SUBNET' ]"
check "File join.sh holds a kubeadm join command with an existing bootstrap token and the correct CA hash" bash -c "[ -n '$TOKEN_ID' ] && grep -Eq 'kubeadm join +[^ ]+:[0-9]+ ' $DIR/join.sh && grep -q -- '--discovery-token-ca-cert-hash sha256:$CA_HASH' $DIR/join.sh && kubectl -n kube-system get secret bootstrap-token-$TOKEN_ID"
check "The bootstrap token in join.sh expires within 8 hours" bash -c "[ -n '$TOKEN_ID' ] && e=\"\$(kubectl -n kube-system get secret bootstrap-token-$TOKEN_ID -o jsonpath='{.data.expiration}' | base64 -d)\" && [ -n \"\$e\" ] && s=\$(date -d \"\$e\" +%s) && n=\$(date +%s) && [ \"\$s\" -gt \"\$n\" ] && [ \"\$s\" -le \$((n + 8 * 3600 + 120)) ]"
