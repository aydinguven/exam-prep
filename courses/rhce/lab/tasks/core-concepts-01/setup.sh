#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/core-concepts-01/reset.sh"

DIR="/home/$LAB_USER/rhce/core-concepts-01"
mkdir -p "$DIR"
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
inventory = ./inventory
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
cat >"$DIR/inventory" <<'EOF'
[smelters]
w1
w2
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"

# A custom fact on every managed node: ansible_local.copper.plant.line
on_node w1 "mkdir -p /etc/ansible/facts.d && printf '[plant]\nline=smelter-1\n' >/etc/ansible/facts.d/copper.fact && chmod 0644 /etc/ansible/facts.d/copper.fact"
on_node w2 "mkdir -p /etc/ansible/facts.d && printf '[plant]\nline=smelter-2\n' >/etc/ansible/facts.d/copper.fact && chmod 0644 /etc/ansible/facts.d/copper.fact"
echo "Ready. Work in $DIR."
