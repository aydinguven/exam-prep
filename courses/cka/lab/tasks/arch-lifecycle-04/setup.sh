#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/cka/arch-lifecycle-04
B=/root/cka-backup/arch-lifecycle-04

rm -rf "$DIR"
mkdir -p "$DIR"
chown -R "$LAB_USER": "$DIR"

# Remember the serial numbers as they are now, so check.sh can tell which certificates
# were renewed after this point.
mkdir -p "$B"
openssl x509 -in /etc/kubernetes/pki/apiserver.crt -noout -serial >"$B/apiserver.serial"
openssl x509 -in /etc/kubernetes/pki/front-proxy-client.crt -noout -serial >"$B/front-proxy-client.serial"
