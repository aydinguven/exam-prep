#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/role-roles-02/reset.sh"

DIR="/home/$LAB_USER/rhce/role-roles-02"
SRC="/opt/rhce/role-roles-02"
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
[plating]
w1
w2
EOF

# A role packed as a tarball, the way a colleague or an internal server would hand it over.
B="$SRC/build/antimony"
mkdir -p "$B/tasks" "$B/defaults" "$B/meta"
cat >"$B/meta/main.yml" <<'EOF'
---
galaxy_info:
  author: lab
  description: Writes a message of the day snippet
  license: MIT
  min_ansible_version: "2.14"
dependencies: []
EOF
cat >"$B/defaults/main.yml" <<'EOF'
---
antimony_message: Maintained with the antimony role
EOF
cat >"$B/tasks/main.yml" <<'EOF'
---
- name: Make sure the snippet directory exists
  ansible.builtin.file:
    path: /etc/motd.d
    state: directory
    mode: "0755"

- name: Write the antimony message of the day
  ansible.builtin.copy:
    content: "{{ antimony_message }}\n"
    dest: /etc/motd.d/antimony
    mode: "0644"
EOF
tar -czf "$SRC/antimony-1.0.0.tar.gz" -C "$SRC/build" antimony
rm -rf "$SRC/build"
chown -R "$LAB_USER": "/home/$LAB_USER/rhce" "$SRC"
echo "Ready. Work in $DIR. The role tarball is $SRC/antimony-1.0.0.tar.gz."
