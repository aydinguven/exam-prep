#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/cont-templates-01/reset.sh"

DIR="/home/$LAB_USER/rhce/cont-templates-01"
mkdir -p "$DIR/group_vars" "$DIR/templates"
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
inventory = ./inventory
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
cat >"$DIR/inventory" <<'EOF'
[app]
w1

[cache]
w2
EOF
cat >"$DIR/group_vars/all.yml" <<'EOF'
---
vanadium_env: staging
EOF
cat >"$DIR/group_vars/app.yml" <<'EOF'
---
vanadium_workers: 4
EOF
cat >"$DIR/group_vars/cache.yml" <<'EOF'
---
vanadium_workers: 2
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"
echo "Ready. Work in $DIR."
