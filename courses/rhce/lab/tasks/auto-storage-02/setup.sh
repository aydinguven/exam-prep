#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/auto-storage-02/reset.sh"

DIR="/home/$LAB_USER/rhce/auto-storage-02"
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
[presses]
w1
w2
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"

# The configuration file the playbook has to edit and archive.
for node in w1 w2; do
  on_node "$node" "mkdir -p /etc/manganese && printf '%s\n' '# manganese service settings' 'mode=test' 'listen=127.0.0.1' 'log_level=debug' 'audit_level=debug' >/etc/manganese/manganese.conf && chmod 0644 /etc/manganese/manganese.conf"
done
echo "Ready. Work in $DIR."
