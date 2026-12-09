#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

for node in w1 w2; do
  on_node "$node" "rm -f /etc/cumin-token.conf; true" || true
done
rm -rf "/home/$LAB_USER/rhce/cont-vault-02"
exit 0
