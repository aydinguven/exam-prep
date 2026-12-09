#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/cfg-ansible-02/reset.sh"

DIR="/home/$LAB_USER/rhce/cfg-ansible-02"
mkdir -p "$DIR"
# No inventory line here on purpose: the navigator settings file has to name the inventory.
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
cat >"$DIR/nickel-hosts" <<'EOF'
[foundry]
w1
w2
EOF
cat >"$DIR/ping.yml" <<'EOF'
---
- name: Reach every host
  hosts: all
  gather_facts: false
  tasks:
    - name: Ping
      ansible.builtin.ping:
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"
echo "Ready. Work in $DIR."
