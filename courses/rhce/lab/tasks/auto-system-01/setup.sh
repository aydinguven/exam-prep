#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/auto-system-01/reset.sh"

DIR="/home/$LAB_USER/rhce/auto-system-01"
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
[transfer]
w1
w2
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"

# A small local package repository on every node (valid metadata, no packages), so the
# repository definition the playbook writes can never block dnf. createrepo_c stays installed.
for node in w1 w2; do
  on_node "$node" "dnf -y -q install createrepo_c >/dev/null && mkdir -p /srv/platinum-repo && createrepo_c -q /srv/platinum-repo && chmod -R a+rX /srv/platinum-repo"
done
echo "Ready. Work in $DIR."
