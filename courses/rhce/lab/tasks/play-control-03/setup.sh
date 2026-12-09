#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/play-control-03/reset.sh"

DIR="/home/$LAB_USER/rhce/play-control-03"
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
[kilns]
w1
w2
EOF
# The broken playbook. Fault 1: "state" is indented one space too far (YAML error).
# Fault 2: the template expression uses barium_mod, a variable that does not exist.
cat >"$DIR/fix.yml" <<'EOF'
---
- name: Barium settings
  hosts: all
  vars:
    barium_mode: active
  tasks:
    - name: Create the settings directory
      ansible.builtin.file:
        path: /etc/barium
         state: directory
        mode: "0755"

    - name: Write the settings file
      ansible.builtin.copy:
        content: "mode={{ barium_mod }}\n"
        dest: /etc/barium/settings.conf
        mode: "0644"
EOF
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"
echo "Ready. Work in $DIR."
