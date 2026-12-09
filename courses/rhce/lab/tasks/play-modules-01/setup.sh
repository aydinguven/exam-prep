#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/play-modules-01/reset.sh"

DIR="/home/$LAB_USER/rhce/play-modules-01"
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
[web]
w1

[db]
w2
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"
echo "Ready. Work in $DIR."
