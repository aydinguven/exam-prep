#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/cont-templates-02/reset.sh"

DIR="/home/$LAB_USER/rhce/cont-templates-02"
mkdir -p "$DIR"
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
inventory = ./inventory
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
# cp1 is a managed host here as well, reached without SSH. The task only reads its facts.
cat >"$DIR/inventory" <<'EOF'
[dev]
w1

[test]
w2

[prod]
cp1 ansible_connection=local
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"
echo "Ready. Work in $DIR."
