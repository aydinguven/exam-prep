#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/za-04/reset.sh"

DIR="/home/$LAB_USER/rhce/exam-a"
REF="/opt/rhce/za-04"
mkdir -p "$DIR" "$REF"
cat >"$DIR/osprey.yml" <<'EOF'
---
- name: Osprey rollout
  hosts: all
  vars:
    osprey_text: default
  tasks:
    - name: Write the banner
      ansible.builtin.copy:
        content: "osprey banner: {{ osprey_text }}\n"
        dest: /etc/osprey-banner
        mode: "0644"
      tags: banner

    - name: Write the marker
      ansible.builtin.copy:
        content: "osprey marker\n"
        dest: /etc/osprey-marker
        mode: "0644"
      tags: marker

    - name: Write the audit note
      ansible.builtin.copy:
        content: "osprey audit\n"
        dest: /etc/osprey-audit
        mode: "0644"
EOF
# A reference copy, so the check can tell whether the playbook was edited.
cp "$DIR/osprey.yml" "$REF/osprey.yml"
chown "$LAB_USER": "/home/$LAB_USER/rhce" "$DIR" "$DIR/osprey.yml"
chown -R "$LAB_USER": "$REF"
echo "Ready. Work in $DIR. The playbook to run is osprey.yml."
