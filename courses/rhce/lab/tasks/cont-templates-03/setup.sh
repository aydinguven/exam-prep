#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/cont-templates-03/reset.sh"

DIR="/home/$LAB_USER/rhce/cont-templates-03"
mkdir -p "$DIR"
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
inventory = ./inventory
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
# Three groups need three hosts: cp1 is managed here too, without SSH. The playbook only writes
# /etc/nutmeg-issue on it.
cat >"$DIR/inventory" <<'EOF'
[dev]
cp1 ansible_connection=local

[test]
w1

[prod]
w2
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"
echo "Ready. Work in $DIR."
