#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# A renewed certificate is as good as the old one, so nothing is rolled back.
# Make sure the API server manifest is in place in case it was moved away and forgotten.
if [ ! -f /etc/kubernetes/manifests/kube-apiserver.yaml ] && [ -f /tmp/kube-apiserver.yaml ]; then
  mv /tmp/kube-apiserver.yaml /etc/kubernetes/manifests/kube-apiserver.yaml
  wait_for 120 kubectl get --raw /readyz
fi
rm -rf /opt/cka/arch-lifecycle-04 /root/cka-backup/arch-lifecycle-04
