#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/auto-system-02/reset.sh"

DIR="/home/$LAB_USER/rhce/auto-system-02"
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
[refinery]
w1
w2
EOF
cat >"$DIR/vars/users.yml" <<'EOF'
---
palladium_users:
  - name: rhodium
    comment: Rhodium operator
  - name: osmium
    comment: Osmium operator
  - name: ruthenium
    comment: Ruthenium operator
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"

# The cron module needs the crontab command on the node. cronie stays installed after a reset.
for node in w1 w2; do
  on_node "$node" "command -v crontab >/dev/null 2>&1 || dnf -y -q install cronie >/dev/null"
done
echo "Ready. Work in $DIR."
