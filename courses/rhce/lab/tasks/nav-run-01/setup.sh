#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/nav-run-01/reset.sh"

DIR="/home/$LAB_USER/rhce/nav-run-01"
REF="/opt/rhce/nav-run-01"
mkdir -p "$DIR" "$REF"
cat >"$DIR/ansible.cfg" <<EOF
[defaults]
inventory = ./inventory
remote_user = $LAB_USER
host_key_checking = False

[privilege_escalation]
become = True
EOF
cat >"$DIR/inventory" <<'EOF'
[active]
w1

[standby]
w2
EOF
cat >"$DIR/site.yml" <<'EOF'
---
- name: Titanium rollout
  hosts: all
  vars:
    banner_text: default
  tasks:
    - name: Write the banner
      ansible.builtin.copy:
        content: "titanium banner: {{ banner_text }}\n"
        dest: /etc/titanium-banner
        mode: "0644"
      tags: banner

    - name: Write the marker
      ansible.builtin.copy:
        content: "titanium marker\n"
        dest: /etc/titanium-marker
        mode: "0644"
      tags: marker

    - name: Write the audit note
      ansible.builtin.copy:
        content: "titanium audit\n"
        dest: /etc/titanium-audit
        mode: "0644"
EOF
# A reference copy, so the check can tell whether the playbook was edited.
cp "$DIR/site.yml" "$REF/site.yml"
chown -R "$LAB_USER": "/home/$LAB_USER/rhce" "$REF"
echo "Ready. Work in $DIR."
