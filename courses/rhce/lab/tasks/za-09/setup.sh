#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/za-09/reset.sh"

DIR="/home/$LAB_USER/rhce/exam-a"
SRC="/opt/rhce/za-09"
mkdir -p "$DIR" "$SRC"
chown "$LAB_USER": "/home/$LAB_USER/rhce" "$DIR"

# A role packed as a tarball, the way a colleague or an internal server would hand it over.
B="$SRC/build/gannet-note"
mkdir -p "$B/tasks" "$B/defaults" "$B/meta"
cat >"$B/meta/main.yml" <<'EOF'
---
galaxy_info:
  author: lab
  description: Writes a one-line note file
  license: MIT
  min_ansible_version: "2.14"
dependencies: []
EOF
cat >"$B/defaults/main.yml" <<'EOF'
---
# Path of the note file on the managed host.
gannet_file: /etc/gannet-note
# Text that follows "note=" in the file.
gannet_text: unset
# Mode of the note file.
gannet_mode: "0644"
EOF
cat >"$B/tasks/main.yml" <<'EOF'
---
- name: Write the gannet note
  ansible.builtin.copy:
    content: "note={{ gannet_text }}\n"
    dest: "{{ gannet_file }}"
    owner: root
    group: root
    mode: "{{ gannet_mode }}"
EOF
tar -czf "$SRC/gannet-note-1.0.0.tar.gz" -C "$SRC/build" gannet-note
rm -rf "$SRC/build"
chown -R "$LAB_USER": "$SRC"

# The collection gannet.toolkit, built locally so the task does not need Ansible Galaxy.
# It is built as the lab user: root would leave files behind that this user cannot read.
as_user "ansible-galaxy collection init gannet.toolkit --init-path $SRC/src >/dev/null"
as_user "ansible-galaxy collection build --force --output-path $SRC $SRC/src/gannet/toolkit >/dev/null"
rm -rf "$SRC/src"
[ -f "$SRC/gannet-toolkit-1.0.0.tar.gz" ] || { echo "Could not build $SRC/gannet-toolkit-1.0.0.tar.gz" >&2; exit 1; }
echo "Ready. Work in $DIR. The tarballs are in $SRC."
