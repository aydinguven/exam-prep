#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# /etc/ansible/facts.d itself stays: other tasks keep their fact files there.
for node in w1 w2; do
  on_node "$node" "rm -f /root/fennel-report.txt /etc/ansible/facts.d/fennel.fact; true" || true
done
rm -rf "/home/$LAB_USER/rhce/core-concepts-02" /opt/rhce/core-concepts-02
exit 0
