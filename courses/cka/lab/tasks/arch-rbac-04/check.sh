#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=arch-rbac-04
export DIR=/opt/cka/arch-rbac-04
export CSR=arch-rbac-04-jane
export SERVER="$(kubectl config view -o jsonpath='{.clusters[0].cluster.server}')"

check "CertificateSigningRequest arch-rbac-04-jane uses signer kubernetes.io/kube-apiserver-client" bash -c '[ "$(kubectl get csr "$CSR" -o jsonpath="{.spec.signerName}")" = "kubernetes.io/kube-apiserver-client" ]'
check "The request is approved and a certificate was issued" bash -c '[ "$(kubectl get csr "$CSR" -o jsonpath="{.status.conditions[?(@.type==\"Approved\")].status}")" = "True" ] && [ -n "$(kubectl get csr "$CSR" -o jsonpath="{.status.certificate}")" ]'
check "/opt/cka/arch-rbac-04/jane.crt is a certificate for CN jane signed by the cluster CA" bash -c 'openssl verify -CAfile /etc/kubernetes/pki/ca.crt "$DIR/jane.crt" && openssl x509 -in "$DIR/jane.crt" -noout -subject | grep -Eq "CN ?= ?jane$"'
check "User jane can get, list and watch Pods in namespace arch-rbac-04" bash -c 'for v in get list watch; do kubectl auth can-i "$v" pods -n "$NS" --as=jane || exit 1; done'
check "User jane cannot delete Pods, read Secrets, or list Pods in namespace default" bash -c '! kubectl auth can-i delete pods -n "$NS" --as=jane && ! kubectl auth can-i get secrets -n "$NS" --as=jane && ! kubectl auth can-i list pods -n default --as=jane'
check "jane.crt and jane.key authenticate against the API server and can list the Pods" bash -c '[ "$(curl -s -o /dev/null -w "%{http_code}" --cacert /etc/kubernetes/pki/ca.crt --cert "$DIR/jane.crt" --key "$DIR/jane.key" "$SERVER/api/v1/namespaces/$NS/pods")" = "200" ]'
