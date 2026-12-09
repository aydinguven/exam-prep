#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

bash "$LAB_DIR/tasks/cont-vault-02/reset.sh"

DIR="/home/$LAB_USER/rhce/cont-vault-02"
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
[pantry]
w1
w2
EOF
cat >"$DIR/cumin.yml" <<'EOF'
---
- name: Deliver the cumin token
  hosts: pantry
  vars_files:
    - vars/cumin.yml
  tasks:
    - name: Write the token file
      ansible.builtin.copy:
        content: "token={{ cumin_token }}\nowner={{ cumin_owner }}\n"
        dest: /etc/cumin-token.conf
        owner: root
        group: root
        mode: "0600"
      no_log: true
EOF
cat >"$DIR/vars/cumin.yml" <<'EOF'
---
cumin_token: first-harvest
cumin_owner: kitchen
EOF

# Encrypt the variable file with the old vault password. The password file is only needed for
# this one command and is removed again.
OLD="$DIR/.old-vault-pass"
echo 'cumin-old-41' >"$OLD"
chown -R "$LAB_USER": "/home/$LAB_USER/rhce"
if ! as_user "cd $DIR && ansible-vault encrypt --vault-password-file $OLD vars/cumin.yml >/dev/null"; then
  rm -f "$OLD"
  echo "ansible-vault could not encrypt vars/cumin.yml. Is ansible-core installed on cp1?" >&2
  exit 1
fi
rm -f "$OLD"
echo "Ready. Work in $DIR. The current vault password of vars/cumin.yml is cumin-old-41."
