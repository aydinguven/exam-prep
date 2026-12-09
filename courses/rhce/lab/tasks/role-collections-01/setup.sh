#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/role-collections-01/reset.sh"

DIR="/home/$LAB_USER/rhce/role-collections-01"
SRC="/opt/rhce/role-collections-01"
mkdir -p "$DIR" "$SRC"
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
inventory = ./inventory
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
cat >"$DIR/inventory" <<'EOF'
[alloys]
w1
w2
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce" "$SRC"

# Build the collection gallium.tools locally, so the task does not need Ansible Galaxy.
# It is built as the lab user: root would leave files behind that this user cannot read.
as_user "ansible-galaxy collection init gallium.tools --init-path $SRC/src >/dev/null"
C="$SRC/src/gallium/tools"
mkdir -p "$C/roles/stamp/tasks" "$C/roles/stamp/defaults" "$C/roles/stamp/meta"
cat >"$C/roles/stamp/meta/main.yml" <<'EOF'
---
galaxy_info:
  author: lab
  description: Writes a stamp file
  license: MIT
  min_ansible_version: "2.14"
dependencies: []
EOF
cat >"$C/roles/stamp/defaults/main.yml" <<'EOF'
---
gallium_stamp_text: unset
EOF
cat >"$C/roles/stamp/tasks/main.yml" <<'EOF'
---
- name: Write the gallium stamp
  ansible.builtin.copy:
    content: "stamp={{ gallium_stamp_text }}\n"
    dest: /etc/gallium-stamp
    mode: "0644"
EOF
chown -R "$LAB_USER": "$SRC"
as_user "ansible-galaxy collection build --force --output-path $SRC $C >/dev/null"
rm -rf "$SRC/src"
[ -f "$SRC/gallium-tools-1.0.0.tar.gz" ] || { echo "Could not build $SRC/gallium-tools-1.0.0.tar.gz" >&2; exit 1; }
echo "Ready. Work in $DIR. The collection tarball is $SRC/gallium-tools-1.0.0.tar.gz."
