#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-secrets-03
DIR=/opt/ckad/env-secrets-03

fresh_ns $NS

rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# The Secret whose key the user decodes.
kubectl -n $NS create secret generic billing-api \
  --from-literal=endpoint=https://billing.internal:8443 \
  --from-literal=client_id=storefront \
  --from-literal=client_secret=q7Rk2mVx9Lp4 >/dev/null

# A self-signed certificate and its key for the TLS Secret. A new pair on every setup.
openssl req -x509 -newkey rsa:2048 -nodes -days 30 \
  -subj "/CN=storefront.example.com" \
  -keyout "$DIR/storefront.key" -out "$DIR/storefront.crt" >/dev/null 2>&1

# openssl writes the key as root with mode 0600: hand both files to the lab user.
chown -R "$LAB_USER": "$DIR"
chmod 644 "$DIR/storefront.crt"
chmod 600 "$DIR/storefront.key"
