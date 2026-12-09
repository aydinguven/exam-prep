#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/auto-system-03/reset.sh"

DIR="/home/$LAB_USER/rhce/auto-system-03"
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
[dev]
w1

[prod]
w2
EOF
cat >"$DIR/vars/users.yml" <<'EOF'
---
saffron_users:
  - name: turmeric
    uid: 4501
    job: developer
  - name: coriander
    uid: 4502
    job: manager
  - name: cinnamon
    uid: 4503
    job: developer
  - name: vanilla
    uid: 4504
    job: manager
  - name: mustard
    uid: 4505
    job: auditor
EOF
echo 'saffron-key-31' >"$DIR/vault-pass.txt"
chmod 0600 "$DIR/vault-pass.txt"
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"
echo "Ready. Work in $DIR."
