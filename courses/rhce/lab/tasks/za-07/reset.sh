#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Both managed nodes, in case the playbook was run against the wrong group. On cp1 only the
# firewall port is taken back: packages a stray run installed there do no harm, and removing
# packages from the control node could take away something it came with.
firewall-cmd --quiet --permanent --remove-port=17081/tcp 2>/dev/null
firewall-cmd --quiet --remove-port=17081/tcp 2>/dev/null
for node in w1 w2; do
  on_node "$node" "
    systemctl disable --now atd >/dev/null 2>&1
    for p in at nmap-ncat mtr; do
      rpm -q \$p >/dev/null 2>&1 && { dnf -y -q remove \$p >/dev/null 2>&1 || { sleep 20; dnf -y -q remove \$p >/dev/null 2>&1; }; }
    done
    firewall-cmd --quiet --permanent --remove-port=17081/tcp 2>/dev/null
    firewall-cmd --quiet --remove-port=17081/tcp 2>/dev/null
    true
  " || true
done
rm -f "/home/$LAB_USER/rhce/exam-a/puffin.yml"
exit 0
