#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-secrets-03
K="kubectl -n $NS"
DIR=/opt/ckad/env-secrets-03

check "/opt/ckad/env-secrets-03/client-secret.txt contains the decoded value of key client_secret" bash -c "[ \"\$(tr -d '[:space:]' < $DIR/client-secret.txt)\" = 'q7Rk2mVx9Lp4' ]"
check "Secret storefront-tls has the type kubernetes.io/tls" bash -c "[ \"\$($K get secret storefront-tls -o jsonpath='{.type}')\" = 'kubernetes.io/tls' ]"
check "The certificate under tls.crt is the one in /opt/ckad/env-secrets-03/storefront.crt" bash -c "[ -s $DIR/storefront.crt ] && [ \"\$($K get secret storefront-tls -o jsonpath='{.data.tls\.crt}' | base64 -d | openssl x509 -noout -fingerprint -sha256)\" = \"\$(openssl x509 -noout -fingerprint -sha256 -in $DIR/storefront.crt)\" ]"
check "The private key under tls.key is the one in /opt/ckad/env-secrets-03/storefront.key" bash -c "[ -s $DIR/storefront.key ] && [ \"\$($K get secret storefront-tls -o jsonpath='{.data.tls\.key}' | base64 -d | sha256sum)\" = \"\$(sha256sum < $DIR/storefront.key)\" ]"
