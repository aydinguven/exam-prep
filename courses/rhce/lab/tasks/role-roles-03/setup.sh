#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/role-roles-03/reset.sh"

DIR="/home/$LAB_USER/rhce/role-roles-03"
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
[clocks]
w1
w2
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"

# Keep the time configuration of both nodes, so that reset.sh can put it back.
for node in w1 w2; do
  on_node "$node" '
    B=/root/rhce-backup/role-roles-03
    mkdir -p "$B"
    rpm -q chrony >/dev/null 2>&1 || dnf -y -q install chrony >/dev/null 2>&1
    [ -f /etc/chrony.conf ] && cp -p /etc/chrony.conf "$B/chrony.conf"
    [ -f /etc/sysconfig/chronyd ] && cp -p /etc/sysconfig/chronyd "$B/chronyd"
    systemctl enable --now chronyd >/dev/null 2>&1
    true
  '
done
echo "Ready. Work in $DIR."
