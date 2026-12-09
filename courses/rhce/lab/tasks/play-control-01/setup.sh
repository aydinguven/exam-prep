#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/play-control-01/reset.sh"

DIR="/home/$LAB_USER/rhce/play-control-01"
mkdir -p "$DIR/vars"
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
inventory = ./inventory
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
cat >"$DIR/inventory" <<'EOF'
[furnaces]
w1
w2
EOF
cat >"$DIR/vars/magnesium.yml" <<'EOF'
---
magnesium_dirs:
  - inbox
  - outbox
  - archive
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"

# What each node says about itself. The playbook has to read this, not guess from the host name.
on_node w1 "echo primary >/etc/magnesium-tier && chmod 0644 /etc/magnesium-tier"
on_node w2 "echo standby >/etc/magnesium-tier && chmod 0644 /etc/magnesium-tier"
echo "Ready. Work in $DIR."
