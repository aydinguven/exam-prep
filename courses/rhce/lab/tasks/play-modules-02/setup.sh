#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/play-modules-02/reset.sh"

DIR="/home/$LAB_USER/rhce/play-modules-02"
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
[dbservers]
w1
w2
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"

# The settings file the playbook has to edit in place.
for node in w1 w2; do
  on_node "$node" "printf '%s\n' '# iridium agent settings' 'level=low' 'owner=nobody' >/etc/iridium.conf && chmod 0644 /etc/iridium.conf"
done
echo "Ready. Work in $DIR."
